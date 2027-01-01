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

/// What one root adds to the bodies of the types it builds (`TypeBodies`): which bodies it reaches, and, for each value a
/// body reads from above, whether this root's calls have it, in which form, and whether every call hands the same value of
/// the root's own.
///
/// The work and the memory grow with the functions the root writes and what each takes. Nothing here asks what a type
/// binds or what answers a read: the module holds both.
struct RootReads {
	/// A body the root reaches by a call of its function, by its place among them.
	struct Function {
		/// The body's index among the module's (`TypeBodies.bodies`).
		let body: Int
		/// The label the walk first reaches the body at, which names its function.
		let label: String
		/// The item of the root's whose construction first reaches the body, the first of its loop where it is in one: the
		/// function is declared before it.
		let firstRootItem: Int
		/// Where the function's rows start among the root's.
		let firstRow: Int
		/// The name the function is called by where the module declares it once, outside every root (`SharedFunction`): the
		/// root neither writes it nor reaches what it calls.
		let sharedName: String?
		/// Whether the forms of the function's rows are the module's, which no call of this root changes.
		let takesRowsAsShared: Bool
	}

	/// A function the module declares once, outside every root, which each root calls and none writes.
	struct SharedFunction {
		let name: String
		/// The form the function takes each of its body's rows in, whichever root calls it.
		let rows: [Row]
	}

	/// One row of a body the root reaches, as this root answers it.
	struct Row {
		/// The forms every call's value is in, joined.
		var form = ReadForm()
		var isCaptured = false
		/// Whether a closure that an `actor`’s initializer takes captures the value (`TypeBody.Row.isCapturedByActor`).
		var isCapturedByActor = false
		/// Whether the function takes a lazy value that a type declares as a plain one in what creates it once for every reader
		/// (`itemsSharingCreation`).
		var sharesCreation = false
		/// Whether the value is a level that the function takes as `sending` (`TypeBody.Row.isSentToActor`).
		var isSentToActor = false
		/// Whether the function takes a closure that reads the level (`TypeBody.Row.isReadByClosureForActor`).
		var isReadByClosureForActor = false
		/// Whether that closure’s result isn’t `sending` (`TypeBody.Row.isReadUncheckedForActor`).
		var isReadUncheckedForActor = false
		/// The value of the root's that every call hands, or one of the two below: the root's items, then what it forwards.
		var rootValue = Self.noValue
		/// No call was asked yet.
		static let noValue: Int32 = -1
		/// The calls hand different values, or one that is no value of the root's.
		static let severalValues: Int32 = -2

		var exists: Bool {
			form.contains(.exists)
		}

		/// Whether every call hands the instance of the wrapper it finds, which something around the call has read already
		/// (`takeInstancesReadAlready(in:)`).
		var takesInstance = false

		/// Whether the function takes the `Sendable` wrapper because a `@Sendable` function captures it, or a closure that an
		/// `actor`’s initializer takes: with the plain one, Swift 6.2 reports "sending value of non-Sendable type '() -> Value'
		/// risks causing data races" in the Swift 6 language mode. Where some call has the plain wrapper as a declaration, it
		/// takes and captures that: its value stays lazy, and the compiler reports the capture. An `actor`’s function also takes
		/// the plain one that a function around it captures from the root (`takeWrappersCapturedFromRoot()`).
		var isCapturedAsSendable: Bool {
			(isCaptured || isCapturedByActor && !takesWrapperCapturedFromRoot) && !form.contains(.isDeclaredLazy) || sharesCreation
		}

		/// Whether some call hands the plain `LazilyInstantiated` that a library’s initializer binds around a value it is handed,
		/// which a function between captures.
		var takesWrapperCapturedFromRoot = false

		/// The root's value the function captures in place of taking a parameter, counted as `rootValue` is.
		var capturedValue: Int?
		/// Whether the function captures the value where each type that makes it binds it, in place of taking a parameter
		/// (`readWhereBound(valuesWhere:)`).
		var isReadWhereBound = false
		/// The item of the function that would bind the captured value again, under the same name and type: it is not written, and
		/// what reads it reads the root's value.
		var itemStoodInFor: Int32?
		/// The member of a loop of builders that every call's value is, where a function that constructs an `actor` may make it.
		var origin = Origin.notAsked
		/// Whether some call hands a value that no function of its caller makes.
		var isHandedOtherValue = false
		/// Whether the function takes what makes the value and not the value (`markRowsHandedMakers(of:)`).
		var takesMaker = false
		/// Whether what makes the value has to give it away, for the initializer of an `actor` takes the value itself: in the
		/// row's function, or in one the function hands what makes the value on to (`findMakersGivingValuesToActors()`).
		var isGivenToActor = false
		/// Whether an `actor` takes none of the values that the row is, and a child that takes one: Swift has to decide whether
		/// what makes the value gives it away (`typesHandingValuesToActors`).
		var isGivenToChildOfActor = false
		/// Whether a function that takes what makes the value makes it, and doesn't only hand its parameter on.
		var isMadeByParameter = false
		/// The member the function makes itself in place of taking a parameter (`findMembersMadeForActors()`).
		var madeMember: LoopMember?
		/// Whether the function hands on what makes the member it may make itself.
		var handsMakerOn = false
		/// Whether the function only hands the value on to functions that make it themselves, or to none.
		var isUnneeded = false
		/// Whether the function takes a closure that returns the value’s lazy wrapper, and not the wrapper
		/// (`findWrappersMadeForEachReader()`).
		var isWrapperReturnedByClosure = false
		/// Whether the value is a `LazilyInstantiated` that a type beneath receives as it is, and the function takes what its
		/// library creates the wrapped value in for every thread, in place of the wrapper (`findRowsHoldingSharedLazyValues()`).
		var holdsSharedLazyValue = false

		/// Whether the function makes the value itself.
		var isMade: Bool {
			madeMember != nil && !isUnneeded || isMadeByParameter
		}

		/// Whether the function takes the value as a parameter.
		var isParameter: Bool {
			exists && capturedValue == nil && !isReadWhereBound && madeMember == nil && !isUnneeded
		}

		/// Whether the wrapper that holds the value is a `SendableLazilyInstantiated`: a `@Sendable` function captures it and no
		/// call has a plain one the user declares, or every call that has a wrapper has a `Sendable` one.
		var isSendableWrapper: Bool {
			isCapturedAsSendable || !form.contains(.isNotSendableWrapper)
		}

		/// Whether that wrapper is the one that creates a lazy value for every reader (`itemsSharingCreation`).
		var isGeneratedWrapper: Bool {
			isSendableWrapper && form.contains(.isGeneratedWrapper)
		}

		/// Whether the function takes the value in a `LazilyInstantiated`.
		var isPlainWrapperTaken: Bool {
			isParameter && !takesMaker && form.contains(.isLazy) && !isSendableWrapper
		}

		/// Whether the function takes the wrapper of a value of the form `handed` as it is, and the call makes none.
		func takesWrapperAsItIs(of handed: ReadForm) -> Bool {
			handed.isSuperset(of: [.exists, .isLazy]) && handed.contains(.isNotSendableWrapper) != isSendableWrapper && handed.contains(.isGeneratedWrapper) == isGeneratedWrapper && handed.contains(.mayBeNil) == form.contains(.mayBeNil)
		}
	}

	/// What every call's value of a row is.
	enum Origin: Equatable {
		/// No call was asked yet.
		case notAsked
		/// The member of a loop of builders, made for the call or bound beside it.
		case member(LoopMember)
		/// The calls hand different values, or one that is no such member.
		case other
	}

	/// A member of a loop of builders: the function whose body binds the loop and the item's index in that body.
	struct LoopMember: Hashable {
		let function: Int
		let item: Int
	}

	/// A level that the root reads of what it is forwarded, through members that only store what they return. Each read finds
	/// the one level, and making the read makes nothing.
	struct LevelOfRoot {
		/// The first of the root's uses of levels that reads it.
		let use: Int32
		/// The name the root binds it under, before all it declares, where some function captures it.
		let name: String
		/// Whether the level is of the `Sendable` family, so that a `@Sendable` function can capture it.
		let isSendable: Bool
	}

	/// The stored members that lead to a level from what the root is forwarded.
	private struct WayOfRoot: Hashable {
		struct Step: Hashable {
			let level: SeamSignature.ScopeEnum.Key
			let position: Int
		}

		let forwarded: Int32
		let steps: [Step]
	}

	/// Where a function is declared that can't stand among the root's own: in the function `function`, before its item `item`.
	struct Place: Equatable {
		let function: Int
		let item: Int
	}

	/// The bodies the root reaches, the root's own first, in the order a walk from the root first reaches them.
	private(set) var functions = [Function]()
	private(set) var rows = [Row]()
	/// The positions of the values the root forwards that some function captures (`Row.capturedValue`), noted as each is found,
	/// so that asking for them visits no row again.
	private(set) var forwardedPositionsCaptured = Set<Int>()
	/// The levels that the root reads of what it is forwarded alone (`findLevelsOfRoot()`).
	private(set) var levelsOfRoot = [LevelOfRoot]()
	/// By the index of the root's use of a level: which of `levelsOfRoot` the use reads.
	private var levelsOfRootByUse = [Int32: Int]()
	/// Those of `levelsOfRoot` that some function captures.
	private(set) var levelsOfRootCaptured = Set<Int>()
	/// The function each function is declared in, by the function's index: `nil` for one declared among the root's own.
	private(set) var places = [Place?]()
	/// The functions that capture a value where a type binds it, and where each is declared (`readWhereBound(valuesWhere:)`): none
	/// of them is among `places`.
	private(set) var valuesReadWhereBound: ValuesReadWhereBound?
	/// The functions that aren’t `@Sendable` though their body asks for it (`leaveSendableOff`).
	private var functionsNotSendable = Set<Int>()

	/// A field that a library hands at a member of one of its levels.
	private struct FieldOfLevel: Hashable {
		let body: Int
		let member: Int32
		let field: Int32
	}

	/// What a library whose level a function makes is handed under a label by what calls the function.
	private struct ParameterOfLibrary: Hashable {
		let level: Int
		let label: String
		/// Whether the library is one that hands the label on to a library its own tree calls, where the label counts only if no
		/// type on the way declares it (`TypeBody.labelsDeclaredAboveInnerLibraries`).
		let isOfInnerLibrary: Bool
	}

	/// The builders that a place an `actor` keeps the object of reads from the code around it, which may keep them too
	/// (`findBuildersSharedWithActors()`).
	private(set) var buildersSharedWithActors = Set<LoopMember>()

	/// The functions that an `actor` may run, which keeps what they make (`findFunctionsRunByActors()`).
	private(set) var functionsRunByActors = Set<Int>()

	/// The functions that make a value for the initializer of an `actor` when it takes one, and those they call
	/// (`findFunctionsMakingValuesForActors()`).
	private(set) var functionsMakingValuesForActors = Set<Int>()

	/// The members of loops whose own functions do (`findFunctionsMakingValuesForActors()`).
	private(set) var membersMadeForActors = Set<LoopMember>()

	/// The rows, by their index among the root's, whose value code outside an `actor` may keep (`findRowsKeptOutsideActors()`).
	private var rowsKeptOutsideActors = Set<Int>()

	/// The rows, by their index among the root's, whose lazy wrapper what the function makes may keep
	/// (`findRowsWhoseWrapperIsKept()`).
	private var rowsWhoseWrapperIsKept = Set<Int>()

	/// The fields whose value is a parameter of the library that every call of the root hands `nil`, as far as the answers found
	/// so far say. Empty until `leaveOutParametersThatEveryCallHandsNil()`.
	private var parametersHandedNil = Set<FieldOfLevel>()
	/// The parameters that each of the root's rows is handed to, by the row's index; those that take each parameter of a library
	/// further out; the fields that hold each one; and what each field answers.
	private var parametersByRow = [Int: [ParameterOfLibrary]]()
	private var parametersOfInnerLibraries = [ParameterOfLibrary: [ParameterOfLibrary]]()
	private var fieldsByParameter = [ParameterOfLibrary: [FieldOfLevel]]()
	private var usesByParameter = [FieldOfLevel: [(caller: Int, call: TypeBody.Call, row: Int)]]()

	/// By function and row: the function's other rows of the label (`findRowsUnlikeOthersOfTheirLabel()`).
	private var otherRowsOfLabel = [[[Int]]]()
	/// The rows, by their index among the root's, that some call may answer with another value than the function's other rows
	/// of their label.
	private var rowsUnlikeOthersOfLabel = Set<Int>()

	private let bodies: [TypeBody]
	private let values: [TypeBody.ReadValue]
	private let labelsReceivedByInnerLibraries: Set<String>
	private let functionByBody: [Int: Int]
	private let sendableConfigurationTypeNames: Set<String>
	/// Whether the `@Sendable` functions of the root are handed what nothing provides, but for `overridesReceived`.
	private let handsUnprovidedValues: Bool
	private let overridesReceived: Set<Property>

	/// - Parameters:
	///   - root: The index of the root's body among the module's. A function the root declares captures a value that every call
	///     takes from one value of the root's, rather than taking it.
	///   - handsUnprovidedValues: Whether a type built in a `@Sendable` function gets the root's override of a value that the
	///     type declares and nothing provides (`TypeBody.ReadValue.isUnprovidedInSendableFunction`).
	///   - step: What the work counts as.
	///   - shared: The function the module declares for a body outside every root, where the root may call it.
	init(root: Int, in module: TypeBodies, handsUnprovidedValues: Bool = false, countedAs step: GenerationWork.Step = .settlingReadsOfRoot, shared: (_ body: Int) -> SharedFunction? = { _ in nil }) {
		self.init(roots: [root], in: module, capturesRootValues: true, handsUnprovidedValues: handsUnprovidedValues, countedAs: step, shared: shared)
	}

	/// The reads of every root of `module` together, whose rows are in every form some root's calls hand over.
	init(everyRootOf module: TypeBodies, countedAs step: GenerationWork.Step = .settlingReadsOfRoot) {
		self.init(roots: module.roots, in: module, capturesRootValues: false, handsUnprovidedValues: false, countedAs: step) { _ in nil }
	}

	/// The reads of every root of `module` together, for the forms that the functions its mocks share take their rows in: where
	/// some mock’s call makes a lazy wrapper, the function takes a closure that returns it.
	init(everyMockOf module: TypeBodies) {
		self.init(everyRootOf: module, countedAs: .settlingReadsOfMock)
		let stepsBefore = rowSteps
		findWrappersMadeForEachReader()
		GenerationWork.record(rowSteps - stepsBefore, by: .settlingReadsOfMock)
	}

	/// What the functions the module declares once, for every root, hand one another (`TypeBody.isDeclaredOncePerModule`):
	/// none reads anything of a root. `nil` where the module declares none. Where one makes a lazy wrapper in what it hands the
	/// closure it takes for what its places hold, that closure takes one that returns it, as each root’s reads find too.
	init?(functionsDeclaredOnceIn module: TypeBodies) {
		let functions = module.bodies.indices.filter { module.bodies[$0].isDeclaredOncePerModule }
		guard !functions.isEmpty else { return nil }
		self.init(roots: functions, in: module, capturesRootValues: false, handsUnprovidedValues: false, countedAs: .settlingReadsOfRoot) { _ in nil }
		let stepsBefore = rowSteps
		findWrappersMadeForEachReader()
		GenerationWork.record(rowSteps - stepsBefore, by: .settlingReadsOfRoot)
	}

	private init(roots: [Int], in module: TypeBodies, capturesRootValues: Bool, handsUnprovidedValues: Bool, countedAs step: GenerationWork.Step, shared: (_ body: Int) -> SharedFunction?) {
		bodies = module.bodies
		values = module.values
		sendableConfigurationTypeNames = module.sendableConfigurationTypeNames
		labelsReceivedByInnerLibraries = module.labelsReceivedByInnerLibraries
		self.step = step
		self.handsUnprovidedValues = handsUnprovidedValues
		overridesReceived = handsUnprovidedValues ? module.overridesReceived(fromRoot: module.bodies[roots[0]]) : []
		var functionByBody = [Int: Int]()
		var toVisit = roots.reversed().map { (body: $0, label: "", firstRootItem: 0) }
		var sharedRows = [(function: Int, rows: [Row])]()
		var rowCount = 0
		while let next = toVisit.popLast() {
			guard functionByBody[next.body] == nil else { continue }
			functionByBody[next.body] = functions.count
			let body = bodies[next.body]
			let isRoot = functions.isEmpty
			let shared = shared(next.body)
			if let shared {
				sharedRows.append((functions.count, shared.rows))
			}
			functions.append(Function(body: next.body, label: next.label, firstRootItem: next.firstRootItem, firstRow: rowCount, sharedName: isRoot ? nil : shared?.name, takesRowsAsShared: shared != nil))
			rowCount += body.rows.count
			guard isRoot || shared == nil else { continue }
			for call in body.calls.reversed() where !call.isInPlace {
				let item = body.items[Int(call.spot)]
				let firstRootItem = isRoot ? Int(item.loop >= 0 ? item.loop : call.spot) : next.firstRootItem
				toVisit.append((Int(call.body), item.property.label, firstRootItem))
			}
		}
		self.functionByBody = functionByBody
		places = [Place?](repeating: nil, count: functions.count)
		rows = [Row](repeating: Row(), count: rowCount)
		for function in functions {
			for (row, held) in bodies[function.body].rows.enumerated() {
				rows[function.firstRow + row].isCaptured = held.isCaptured
				rows[function.firstRow + row].isCapturedByActor = held.isCapturedByActor
				rows[function.firstRow + row].isSentToActor = held.isSentToActor
				rows[function.firstRow + row].isReadByClosureForActor = held.isReadByClosureForActor
				rows[function.firstRow + row].isReadUncheckedForActor = held.isReadUncheckedForActor
			}
		}
		for (function, shared) in sharedRows {
			rows.replaceSubrange(functions[function].firstRow..<(functions[function].firstRow + shared.count), with: shared)
		}
		answerRows()
		let takesInstances = takeInstancesReadAlready(in: module)
		if takeInstancesReadByActors() || takesInstances {
			clearFormsOfRows()
			answerRows()
		}
		shareCreationsOfLazyValues()
		findRowsHoldingSharedLazyValues()
		if capturesRootValues {
			findMembersMadeForActors()
			findBuildersSharedWithActors()
			findFunctionsRunByActors()
			findRowsKeptOutsideActors()
			findRowsWhoseWrapperIsKept()
			findLevelsOfRoot()
			findRootValues()
			findWrappersMadeForEachReader()
			findValuesMadeByParameters()
			findMakersGivingValuesToActors()
			findFunctionsMakingValuesForActors()
		}
		GenerationWork.record(functions.count + rowSteps, by: step)
	}

	/// What the work that grows with these reads counts as.
	let step: GenerationWork.Step
	private var rowSteps = 0
	/// Whether some function takes a closure that returns a value’s lazy wrapper (`Row.isWrapperReturnedByClosure`).
	private(set) var returnsWrappersByClosure = false
	/// The rows whose functions take what makes the value (`markRowsHandedMakers(of:)`).
	private var rowsTakingMakers = [(function: Int, row: Int32)]()
	/// The types of the children that take a value beside an `actor` and that the actor takes, by the value. Where all of them
	/// are `Sendable`, the actor takes nothing of the value with them, and else it takes it all: SafeDI can't know which, so
	/// the generated code asks Swift (`RootCode`).
	private(set) var typesHandingValuesToActors = [Property: [TypeHandingValues]]()
	/// The type of a child that takes a value beside an `actor`, and the type that erases the child for the actor, if any. The
	/// actor takes nothing of the value where either of the two is `Sendable`.
	struct TypeHandingValues: Hashable {
		let type: TypeDescription
		let eraser: TypeDescription?
	}

	/// The rows whose functions hand on what makes their value, by the row that takes it, each by its index in `rows`.
	private var rowsHandingMakersOn = [Int: [Int]]()

	/// The rows that some call hands a function declared for the value, by their index in `rows`: only there does the generated
	/// code say to whom the value is given (`RootCode.maker(of:givenTo:of:in:)`).
	private var rowsHandedDeclaredMakers = Set<Int>()

	/// Answers the rows again, reading what a library hands its places of its own parameters as what the root's calls of the
	/// library hand it. A parameter only if available that every call hands `nil` is `nil` at each place too, so no function
	/// takes it or captures it. Asked only where a `@Sendable` function would capture a wrapper that is not `Sendable`.
	///
	/// A library whose own tree builds it again under a declaration of the label hands its places other values too, which is an
	/// error before any root is written (`boundByPassingUpSeam`). A library that another library calls gets what the root hands
	/// that one, unless a type of the other one's tree declares the label on the way. It visits each answer of the root's levels
	/// once, and for each parameter that a level reads, or that a library hands on to one it calls, the calls that hand the level
	/// on, as many as the root writes.
	mutating func leaveOutParametersThatEveryCallHandsNil() {
		let stepsBefore = rowSteps
		var callersByLevel = [Int: [(function: Int, spot: Int32)]]()
		for (caller, function) in functions.enumerated() {
			for call in bodies[function.body].calls {
				callersByLevel[Int(call.body), default: []].append((caller, call.spot))
			}
		}
		var parameters = [ParameterOfLibrary]()
		for (caller, function) in functions.enumerated() {
			let level = bodies[function.body]
			guard case .level = level.kind, !level.isDeclaredOncePerModule else { continue }
			for call in level.calls {
				for (row, answer) in call.answers.enumerated() {
					guard case let .field(member, field) = answer else { continue }
					let handed = level.members[Int(member)]
					guard handed.fieldsAreParameters[Int(field)] else { continue }
					let parameter = FieldOfLevel(body: function.body, member: member, field: field)
					if parametersHandedNil.insert(parameter).inserted {
						let taken = ParameterOfLibrary(level: caller, label: handed.fields[Int(field)].label, isOfInnerLibrary: false)
						if fieldsByParameter[taken] == nil {
							parameters.append(taken)
						}
						fieldsByParameter[taken, default: []].append(parameter)
					}
					if !call.isInPlace {
						usesByParameter[parameter, default: []].append((caller, call, row))
					}
				}
			}
		}
		for parameter in parametersAlwaysHandedValues(among: parameters, callersByLevel: callersByLevel) {
			_ = handValue(to: parameter)
		}
		guard !parametersHandedNil.isEmpty else { return }
		itemsSharingCreation.removeAll()
		callsSharingCreation.removeAll()
		functionsMakingSharedValues.removeAll()
		mayCaptureDeclaredWrapper = false
		for row in rows.indices {
			rows[row].form = []
			rows[row].sharesCreation = false
			rows[row].rootValue = Row.noValue
			rows[row].capturedValue = nil
			rows[row].takesWrapperCapturedFromRoot = false
			rows[row].isWrapperReturnedByClosure = false
			rows[row].holdsSharedLazyValue = false
		}
		returnsWrappersByClosure = false
		forwardedPositionsCaptured.removeAll()
		levelsOfRootCaptured.removeAll()
		answerRows()
		shareCreationsOfLazyValues()
		findRowsHoldingSharedLazyValues()
		findRootValues()
		findWrappersMadeForEachReader()
		GenerationWork.record(rowSteps - stepsBefore, by: .settlingReadsOfRoot)
	}

	/// Has no function take the rows `rowsByBody`, which lead to nothing that reads them (`MockValuesHiddenInLoops.rowsLeftOut`).
	mutating func leaveOut(_ rowsByBody: [Int: [Int]]) {
		guard !rowsByBody.isEmpty else { return }
		for function in functions {
			for row in rowsByBody[function.body, default: []] {
				rows[function.firstRow + row].form = []
				rows[function.firstRow + row].rootValue = Row.noValue
				rows[function.firstRow + row].capturedValue = nil
			}
		}
		let firstForwarded = bodies[functions[0].body].items.count
		let firstLevel = firstForwarded + bodies[functions[0].body].forwarded.count
		let captured = Set(rows.lazy.compactMap(\.capturedValue))
		forwardedPositionsCaptured = Set(captured.lazy.filter { (firstForwarded..<firstLevel).contains($0) }.map { $0 - firstForwarded })
		levelsOfRootCaptured = Set(captured.lazy.filter { $0 >= firstLevel }.map { $0 - firstLevel })
		GenerationWork.record(rows.count, by: .settlingReadsOfRoot)
	}

	/// Finds, for each of `parameters`, the rows of the root's calls that it is handed, from the library whose
	/// level hands it out to the one that the root calls, and returns those that some caller may always hand a value.
	private mutating func parametersAlwaysHandedValues(among parameters: [ParameterOfLibrary], callersByLevel: [Int: [(function: Int, spot: Int32)]]) -> [ParameterOfLibrary] {
		var answersByCaller = [Int: [String: TypeBody.Answer]]()
		var alwaysHandedValues = [ParameterOfLibrary]()
		var toVisit = parameters
		var visited = Set(toVisit)
		while let parameter = toVisit.popLast() {
			guard case let .level(key) = bodies[functions[parameter.level].body].kind else { continue }
			for caller in callersByLevel[functions[parameter.level].body] ?? [] {
				rowSteps += 1
				let body = bodies[functions[caller.function].body]
				switch body.kind {
				case .libraryCall where body.scope.instantiable.concreteInstantiable == key.seamType && (!parameter.isOfInnerLibrary || labelsReceivedByInnerLibraries.contains(parameter.label) && !body.labelsDeclaredAboveInnerLibraries.contains(parameter.label)):
					if answersByCaller[caller.function] == nil {
						rowSteps += body.reads.count
						answersByCaller[caller.function] = Dictionary(body.reads.map { (values[Int($0.value)].property.label, $0.answer) }, uniquingKeysWith: { first, _ in first })
					}
					if case let .row(row) = answersByCaller[caller.function]?[parameter.label] {
						parametersByRow[index(ofRow: row, in: caller.function), default: []].append(parameter)
					} else {
						alwaysHandedValues.append(parameter)
					}
				case .level where !body.isDeclaredOncePerModule && body.members[Int(caller.spot)].handsOnlyParameter(named: parameter.label):
					let parameterFurtherOut = ParameterOfLibrary(level: caller.function, label: parameter.label, isOfInnerLibrary: true)
					parametersOfInnerLibraries[parameterFurtherOut, default: []].append(parameter)
					if visited.insert(parameterFurtherOut).inserted {
						toVisit.append(parameterFurtherOut)
					}
				case .libraryCall, .level, .type, .placeBuilder:
					alwaysHandedValues.append(parameter)
				}
			}
		}
		return alwaysHandedValues
	}

	/// Notes that some call of the root hands `parameter` a value, and so each library beneath that is handed it too. Returns
	/// the fields that hold the value and were taken for `nil` so far.
	private mutating func handValue(to parameter: ParameterOfLibrary) -> [FieldOfLevel] {
		var fields = [FieldOfLevel]()
		var toVisit = [parameter]
		while let parameter = toVisit.popLast() {
			rowSteps += 1
			for field in fieldsByParameter.removeValue(forKey: parameter) ?? [] where parametersHandedNil.remove(field) != nil {
				fields.append(field)
			}
			toVisit += parametersOfInnerLibraries.removeValue(forKey: parameter) ?? []
		}
		return fields
	}

	/// Whether some call of the root hands what `answer` finds in the function `function`, for a parameter that a library hands
	/// its places; `true` for every other answer.
	func isHandedToParameter(_ answer: TypeBody.Answer, in function: Int) -> Bool {
		if case let .field(member, field) = answer {
			!parametersHandedNil.contains(FieldOfLevel(body: functions[function].body, member: member, field: field))
		} else {
			true
		}
	}

	/// The function that builds the body of index `body`, which the root reaches.
	func function(ofBody body: Int32) -> Int {
		functionByBody[Int(body)] ?? 0
	}

	/// The body of the function of index `index`.
	func body(of index: Int) -> TypeBody {
		bodies[functions[index].body]
	}

	/// The value that `row` of a body reads.
	func value(of row: TypeBody.Row) -> TypeBody.ReadValue {
		values[Int(row.value)]
	}

	/// Whether the root reaches the body of index `body`.
	func reaches(body: Int32) -> Bool {
		functionByBody[Int(body)] != nil
	}

	/// Where the root's answer to what `call`, of the function `caller`, hands its closure as the row `row` is.
	func index(ofRow row: Int32, handedByCallAt call: Int32, of caller: Int) -> Int {
		let level = bodies[Int(bodies[functions[caller].body].calls[Int(call)].body)]
		return index(ofRow: row, in: function(ofBody: level.placeBuilder))
	}

	/// Where the root's answer to the row `row` of the function `function` is.
	func index(ofRow row: Int32, in function: Int) -> Int {
		functions[function].firstRow + Int(row)
	}

	/// The row that `answer` is, of the function itself or of a closure that a call of it hands a library's function.
	private func indexOfRow(answering answer: TypeBody.Answer, in function: Int) -> Int? {
		switch answer {
		case let .row(row):
			index(ofRow: row, in: function)
		case let .handed(call, row):
			index(ofRow: row, handedByCallAt: call, of: function)
		case .item, .made, .forwarded, .field, .level, .nothing, .notBoundYet:
			nil
		}
	}

	/// The form a read answered by `answer` finds its value in, where `form` is the form the body itself gives it in.
	func form(of answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> ReadForm {
		let above: Row
		switch answer {
		case let .row(row):
			above = rows[index(ofRow: row, in: function)]
		case let .handed(call, row):
			above = rows[index(ofRow: row, handedByCallAt: call, of: function)]
		case .field:
			return isHandedToParameter(answer, in: function) ? form : []
		case let .item(item) where form.contains(.isLazy) && itemsSharingCreation.contains(LoopMember(function: function, item: Int(item))):
			return form.subtracting([.isNotSendableWrapper, .isDeclaredLazy]).union(.isGeneratedWrapper)
		case .item, .made, .forwarded, .level, .nothing, .notBoundYet:
			return form
		}
		guard above.exists else { return [] }
		// The row is a lazy wrapper that the body's type declares, and the read takes its instance.
		guard !form.contains(.isLazy) else { return form }
		var form = above.form
		// A function that captures the plain wrapper of a library's initializer has no `Sendable` one to hand on.
		if above.isCapturedAsSendable, !capturesPlainWrapper(above) {
			form.remove(.isNotSendableWrapper)
		}
		if above.sharesCreation {
			form.remove(.isDeclaredLazy)
		}
		if !above.isGeneratedWrapper {
			form.remove(.isGeneratedWrapper)
		}
		return form
	}

	/// Whether the function captures a plain `LazilyInstantiated` of the root's for `row`, in place of taking a parameter.
	private func capturesPlainWrapper(_ row: Row) -> Bool {
		row.capturedValue.flatMap(property(ofRootValue:))?.propertyType.isNonSendableWrapper ?? false
	}

	/// The property of the root's value `value`, counted as `Row.capturedValue` is: `nil` for a level, which has none.
	private func property(ofRootValue value: Int) -> Property? {
		let root = bodies[functions[0].body]
		return if value < root.items.count {
			root.items[value].property
		} else if value < root.items.count + root.forwarded.count {
			root.forwarded[value - root.items.count]
		} else {
			nil
		}
	}

	/// What answers the row `row` of the body that `call`, of the function `caller`, calls, under this root.
	func answer(toRow row: Int, handedBy call: TypeBody.Call, of caller: Int) -> TypeBody.Answer {
		leavesOut(row, handedBy: call, of: caller) ? .nothing : call.answers[row]
	}

	/// The names that the root binds and nothing under it reads (`TypeBody.namesOfValuesUnread(where:)`).
	var namesUnreadByRoot: Set<String> {
		bodies[functions[0].body].namesOfValuesUnread { row, call in
			let value = values[Int(bodies[Int(call.body)].rows[row].value)]
			return !leavesOut(row, handedBy: call, of: 0) && (!value.isUnprovidedInSendableFunction || handsUnprovided(value, answeredBy: call.answers[row], in: 0))
		}
	}

	/// Whether `call`, of the function `caller`, hands `nil` for what nothing provides because a `@Sendable` function makes the
	/// call again (`TypeBody.Call.isRepeatedInSendableFunction`), whose types get `nil` under this root, or because a
	/// `@Sendable` function would capture a property that `caller` binds to `nil`. SafeDI doesn’t know whether that property’s
	/// type is `Sendable`, and where it isn’t, Swift 6.2 reports "capture of 'onTap' with non-Sendable type '(() -> Void)?' in a
	/// '@Sendable' closure".
	private func leavesOut(_ row: Int, handedBy call: TypeBody.Call, of caller: Int) -> Bool {
		let held = bodies[Int(call.body)].rows[row]
		let isReadInSendableFunction = held.isCaptured || bodies[Int(call.body)].isSendable
		guard !isReadInSendableFunction || !isBoundToNil(call.answers[row], in: caller) else { return true }
		guard call.isRepeatedInSendableFunction else { return false }
		let value = values[Int(held.value)]
		return (value.passesUnprovided || held.isDeclaredOnlyIfAvailable) && !handsUnprovided(value, answeredBy: call.answers[row], in: caller)
	}

	/// Whether `answer` finds a property of the function `caller` that nothing provides, so the function binds it to `nil`.
	private func isBoundToNil(_ answer: TypeBody.Answer, in caller: Int) -> Bool {
		if case let .item(item) = answer, case .unavailable = bodies[functions[caller].body].items[Int(item)].kind {
			true
		} else {
			false
		}
	}

	/// Whether a `@Sendable` function gets `value`, which nothing provides, where `answer` finds it in the function `caller`:
	/// under a root whose `@Sendable` functions are handed such values, or past a type that instantiates it only if available.
	private func handsUnprovided(_ value: TypeBody.ReadValue, answeredBy answer: TypeBody.Answer, in caller: Int) -> Bool {
		handsUnprovidedValues && !overridesReceived.contains(value.property)
			|| value.passesUnprovided && isHandedPastUnprovided(value, answeredBy: answer, in: caller)
	}

	/// The form `call` of the function `caller` hands the row `called`, which its own row `row` answers. A plain wrapper a
	/// library makes around a value it is handed is no declaration that could be made `Sendable`, so a row a `@Sendable`
	/// function captures takes its instance.
	func form(handedBy call: TypeBody.Call, atRow row: Int, in caller: Int, to called: Int) -> ReadForm {
		guard !leavesOut(row, handedBy: call, of: caller) else { return [] }
		let form = form(of: call.answers[row], given: call.forms[row], in: caller).subtracting([.isOnlyWhereSet, .isBehindOverride])
		guard !rows[called].takesInstance else { return form.subtracting([.isLazy, .isDeclaredLazy, .isNotSendableWrapper]) }
		guard case .field = call.answers[row], rows[called].isCaptured, form.isSuperset(of: [.isLazy, .isNotSendableWrapper]), !form.contains(.isDeclaredLazy) else { return form }
		return form.subtracting(.isLazy)
	}

	/// Visits every row of a function that the calls of its callers answer from a row of theirs, as the callers' rows
	/// change, from what the calls answer themselves. `answer` merges one call's answer into the called row and says whether
	/// that changed it.
	private mutating func settle(_ merge: (_ reads: inout RootReads, _ caller: Int, _ call: TypeBody.Call, _ row: Int, _ called: Int) -> Bool) {
		var changed = [(function: Int, row: Int)]()
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			for call in bodies[function.body].calls where !call.isInPlace {
				let called = self.function(ofBody: call.body)
				guard !functions[called].takesRowsAsShared else { continue }
				for row in call.answers.indices {
					rowSteps += 1
					if merge(&self, caller, call, row, functions[called].firstRow + row) {
						changed.append((called, row))
					}
				}
			}
		}
		while let (caller, row) = changed.popLast() {
			// Read in place, since a copy of the body for each row takes longer than what is read.
			let body = functions[caller].body
			let fieldsHanded = (parametersByRow[functions[caller].firstRow + row] ?? []).flatMap { handValue(to: $0) }
			for field in fieldsHanded {
				for use in usesByParameter[field] ?? [] {
					rowSteps += 1
					let called = function(ofBody: use.call.body)
					if merge(&self, use.caller, use.call, use.row, functions[called].firstRow + use.row) {
						changed.append((called, use.row))
					}
				}
			}
			for use in bodies[body].uses(ofRow: row) {
				rowSteps += 1
				let call = bodies[body].calls[Int(use.call)]
				guard !call.isInPlace else { continue }
				let called = function(ofBody: call.body)
				guard !functions[called].takesRowsAsShared else { continue }
				if merge(&self, caller, call, Int(use.row), functions[called].firstRow + Int(use.row)) {
					changed.append((called, Int(use.row)))
				}
			}
			guard row < bodies[body].handedUses.count else { continue }
			// A caller another root alone reaches, by a copy of the level's callers, is none of this root's.
			for use in bodies[body].handedUses[row] {
				rowSteps += 1
				guard let caller = functionByBody[Int(use.body)] else { continue }
				let call = bodies[Int(use.body)].calls[Int(use.call)]
				let called = function(ofBody: call.body)
				if merge(&self, caller, call, Int(use.row), functions[called].firstRow + Int(use.row)) {
					changed.append((called, Int(use.row)))
				}
			}
		}
	}

	/// Whether what `answer` finds in the function `caller` reaches a `@Sendable` function past a type that instantiates it
	/// only if available, where nothing builds it: unless it is an override that no type beneath the mock reads under a rename
	/// (`TypeBody.overridesReadUnderRename`), as in 2.4.6. SafeDI doesn’t know whether the override is `Sendable`, and
	/// elsewhere a mock compiles without the capture.
	private func isHandedPastUnprovided(_ value: TypeBody.ReadValue, answeredBy answer: TypeBody.Answer, in caller: Int) -> Bool {
		let body = bodies[functions[caller].body]
		return body.origin(of: answer) != .overrideOfOnlyIfAvailable || body.overridesReadUnderRename.contains(value.property)
	}

	/// Joins, for each row, the forms its calls' values are in.
	private mutating func answerRows() {
		settle { reads, caller, call, row, called in
			let held = reads.bodies[Int(call.body)].rows[row]
			let value = reads.values[Int(held.value)]
			guard !value.isUnprovidedInSendableFunction || reads.handsUnprovided(value, answeredBy: call.answers[row], in: caller) else { return false }
			// Whether a wrapper is `Sendable` is asked once every row knows whether a wrapper holds it.
			let form = reads.form(handedBy: call, atRow: row, in: caller, to: called).subtracting(.isNotSendableWrapper)
			guard !reads.rows[called].form.isSuperset(of: form) else { return false }
			reads.rows[called].form.formUnion(form)
			return true
		}
		// A parameter read only if available is declared optional, so what it hands on may be `nil`.
		for function in functions where !function.takesRowsAsShared {
			for (row, held) in bodies[function.body].rows.enumerated() where values[Int(held.value)].acceptsOptional && rows[function.firstRow + row].form.intersection([.exists, .isLazy]) == .exists {
				rows[function.firstRow + row].form.insert(.mayBeNil)
			}
		}
		guard rows.contains(where: { $0.form.contains(.isLazy) }) else { return }
		settle { reads, caller, call, row, called in
			guard reads.rows[called].exists, !reads.rows[called].form.contains(.mayBeNil) else { return false }
			// A call without the value hands `nil`.
			let form = reads.form(handedBy: call, atRow: row, in: caller, to: called)
			guard form.contains(.mayBeNil) || !form.contains(.exists) else { return false }
			reads.rows[called].form.insert(.mayBeNil)
			return true
		}
		settle { reads, caller, call, row, called in
			guard reads.rows[called].form.contains(.isLazy), !reads.rows[called].form.contains(.isNotSendableWrapper) else { return false }
			let form = reads.form(handedBy: call, atRow: row, in: caller, to: called)
			// An instance another call hands can go into a `Sendable` wrapper: `SendableLazilyInstantiated` is declared with
			// `T: Sendable`, so the call that has one says that the type is. A plain wrapper made in its place could be given to an
			// actor only once: Swift 6.2 reports "sending 'configuration' risks causing data races".
			guard form.isSuperset(of: [.isLazy, .isNotSendableWrapper]) else { return false }
			reads.rows[called].form.insert(.isNotSendableWrapper)
			return true
		}
		guard !itemsSharingCreation.isEmpty || rows.contains(where: \.sharesCreation) else { return }
		settle { reads, caller, call, row, called in
			guard reads.rows[called].form.contains(.isLazy), !reads.rows[called].isGeneratedWrapper, reads.rows[called].isSendableWrapper, reads.form(handedBy: call, atRow: row, in: caller, to: called).contains(.isGeneratedWrapper) else { return false }
			reads.rows[called].form.insert(.isGeneratedWrapper)
			return true
		}
	}

	/// Marks the rows that take the instance of a plain `LazilyInstantiated`, which their `@Sendable` functions could not
	/// capture, where that makes no value earlier: the type each call is made for reads the instance itself, or takes it as
	/// such a row does, or the type the function builds reads it. As in 2.4.6. Says whether it marked one.
	///
	/// Only a type of a loop takes it, and only of a value that the loop makes again in a `SendableLazilyInstantiated`, whose
	/// constraint shows that the instance is `Sendable`. A capture of any other instance would hide that two threads may share
	/// it: the Swift 5 language mode says nothing about that, where it warns about the captured wrapper.
	private mutating func takeInstancesReadAlready(in module: TypeBodies) -> Bool {
		var candidates = [(row: Int, value: ValueOfLoop)]()
		for function in functions where !function.takesRowsAsShared {
			let body = bodies[function.body]
			for (row, held) in body.rows.enumerated() {
				let index = function.firstRow + row
				guard rows[index].isCaptured,
				      rows[index].form.isSuperset(of: [.exists, .isLazy, .isDeclaredLazy, .isNotSendableWrapper]),
				      !rows[index].form.contains(.mayBeNil)
				else { continue }
				// Where the loop has a `Sendable` builder, a plain function calls into it and is not in it itself.
				let bodyInLoop = module.sendableCopy(of: body).map { bodies[$0] } ?? body
				candidates.append((index, ValueOfLoop(loop: bodyInLoop.loopOfCalls, label: values[Int(held.value)].property.label)))
			}
		}
		guard !candidates.isEmpty else { return false }
		let valuesMadeAgain = valuesLoopsMakeAgainInSendableWrappers()
		var isAnyRowMarked = false
		for candidate in candidates where valuesMadeAgain.contains(candidate.value) {
			rows[candidate.row].takesInstance = true
			isAnyRowMarked = true
		}
		guard isAnyRowMarked else { return false }
		findRowsUnlikeOthersOfTheirLabel()
		var valuesRead = [Int: Set<TypeBody.Answer>]()
		settle { reads, caller, call, row, called in
			guard reads.rows[called].takesInstance,
			      !reads.findsInstanceReadAlready(call.answers[row], in: caller, valuesRead: &valuesRead),
			      !reads.typeReadsInstance(.row(Int32(row)), in: reads.function(ofBody: call.body), valuesRead: &valuesRead)
			else { return false }
			reads.rows[called].takesInstance = false
			return true
		}
		return rows.contains(where: \.takesInstance)
	}

	/// Marks the rows that take the instance of a plain `LazilyInstantiated` in a loop of calls in which an `actor` takes the
	/// instance itself, where that makes no value earlier. What is built beneath the `actor` would else be handed a closure that
	/// returns the wrapper, and in the Swift 6 language mode Swift 6.2 reports "sending value of non-Sendable type" for the level
	/// that captures it. Says whether it marked one.
	///
	/// Only a value whose type surely is `Sendable` is taken so (`TypeBody.rowsReadAtOnceByActor`): with any other, the compiler has
	/// to see what the `actor` would share.
	private mutating func takeInstancesReadByActors() -> Bool {
		let actors = functions.indices.filter { !functions[$0].takesRowsAsShared && !bodies[functions[$0].body].rowsReadAtOnceByActor.isEmpty }
		var valuesTaken = Set<Property>()
		for actor in actors {
			let body = bodies[functions[actor].body]
			for row in body.rowsReadAtOnceByActor where holdsPlainWrapper(index(ofRow: row, in: actor)) {
				valuesTaken.insert(values[Int(body.rows[Int(row)].value)].property.instanceOrValue)
			}
		}
		guard !valuesTaken.isEmpty else { return false }
		var marked = Set<Int>()
		for function in functions where !function.takesRowsAsShared {
			let body = bodies[function.body]
			rowSteps += body.rows.count
			for (row, held) in body.rows.enumerated() {
				let index = function.firstRow + row
				guard !rows[index].takesInstance, holdsPlainWrapper(index), valuesTaken.contains(values[Int(held.value)].property.instanceOrValue) else { continue }
				rows[index].takesInstance = true
				marked.insert(index)
			}
		}
		findRowsUnlikeOthersOfTheirLabel()
		settle { reads, caller, call, row, called in
			guard marked.contains(called), reads.rows[called].takesInstance,
			      reads.form(of: call.answers[row], given: call.forms[row], in: caller).contains(.isLazy),
			      !reads.isInstanceTaken(call.answers[row], in: caller),
			      !reads.actorTakesInstance(.row(Int32(row)), in: reads.function(ofBody: call.body))
			else { return false }
			reads.rows[called].takesInstance = false
			return true
		}
		return marked.contains { rows[$0].takesInstance }
	}

	/// Whether the row of index `row` takes a plain `LazilyInstantiated`.
	private func holdsPlainWrapper(_ row: Int) -> Bool {
		rows[row].form.isSuperset(of: [.exists, .isLazy, .isNotSendableWrapper])
	}

	/// Whether the function `function` has the instance of what `answer` finds there: its row takes it, or its `actor` does.
	private func isInstanceTaken(_ answer: TypeBody.Answer, in function: Int) -> Bool {
		if case let .row(row) = answer, rows[index(ofRow: row, in: function)].takesInstance {
			true
		} else {
			actorTakesInstance(answer, in: function)
		}
	}

	/// Whether the `actor` that the function `function` builds takes the instance of what `answer` finds there at once.
	private func actorTakesInstance(_ answer: TypeBody.Answer, in function: Int) -> Bool {
		bodies[functions[function].body].rowsReadAtOnceByActor.contains { handSameValue(.row($0), answer, in: function) }
	}

	/// A value that types of a loop of calls read.
	private struct ValueOfLoop: Hashable {
		/// The loop's first body (`TypeBody.loopOfCalls`).
		let loop: Int32
		let label: String
	}

	/// The values that a type of a loop hands the loop in a `SendableLazilyInstantiated` of its own.
	private mutating func valuesLoopsMakeAgainInSendableWrappers() -> Set<ValueOfLoop> {
		var made = Set<ValueOfLoop>()
		for (caller, function) in functions.enumerated() where bodies[function.body].isInLoopOfCalls {
			let body = bodies[function.body]
			for call in body.calls {
				let called = bodies[Int(call.body)]
				guard called.loopOfCalls == body.loopOfCalls else { continue }
				rowSteps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					if case .row = answer {
						continue
					}
					let form = form(of: answer, given: call.forms[row], in: caller)
					guard form.isSuperset(of: [.exists, .isLazy]), !form.contains(.isNotSendableWrapper) else { continue }
					made.insert(ValueOfLoop(loop: body.loopOfCalls, label: values[Int(called.rows[row].value)].property.label))
				}
			}
		}
		return made
	}

	/// Whether what `answer` finds in the function `caller` is an instance there, or a wrapper whose instance the function's
	/// type reads.
	private mutating func findsInstanceReadAlready(_ answer: TypeBody.Answer, in caller: Int, valuesRead: inout [Int: Set<TypeBody.Answer>]) -> Bool {
		if case let .row(row) = answer, rows[index(ofRow: row, in: caller)].takesInstance {
			true
		} else {
			typeReadsInstance(answer, in: caller, valuesRead: &valuesRead)
		}
	}

	/// Whether the type that the function `function` builds takes the instance of what `answer` finds there. `valuesRead`
	/// holds what each function asked before reads.
	private mutating func typeReadsInstance(_ answer: TypeBody.Answer, in function: Int, valuesRead: inout [Int: Set<TypeBody.Answer>]) -> Bool {
		if let values = valuesRead[function] {
			return values.contains { handSameValue($0, answer, in: function) }
		} else {
			let body = bodies[functions[function].body]
			var found = Set<TypeBody.Answer>()
			if case .type = body.kind {
				rowSteps += body.reads.count
				for read in body.reads where isMadeForType(read, in: body) && !read.isInSendableClosure && !read.isInClosureSentToActor {
					if case .constant = values[Int(read.value)].property.propertyType {
						found.insert(read.answer)
					}
				}
			}
			valuesRead[function] = found
			return found.contains { handSameValue($0, answer, in: function) }
		}
	}

	/// Whether `read` is made for the type that `body` builds: for its initializer, or for a property that receives the value
	/// under another name, which the function binds before it builds the type.
	private func isMadeForType(_ read: TypeBody.Read, in body: TypeBody) -> Bool {
		if body.items.indices.contains(Int(read.spot)), case .alias = body.items[Int(read.spot)].kind {
			true
		} else {
			read.spot == Int32(body.items.count)
		}
	}

	/// Finds the rows of one function that read one label, as required and only if available, and that some call may answer with
	/// different values. The others of the label are one value.
	private mutating func findRowsUnlikeOthersOfTheirLabel() {
		otherRowsOfLabel = functions.map { function in
			let labels = bodies[function.body].rows.map { values[Int($0.value)].property.label }
			let rowsByLabel = Dictionary(grouping: labels.indices, by: { labels[$0] })
			return labels.enumerated().map { row, label in
				(rowsByLabel[label] ?? []).filter { $0 != row }
			}
		}
		settle { reads, caller, call, row, called in
			guard !reads.rowsUnlikeOthersOfLabel.contains(called) else { return false }
			for other in reads.otherRowsOfLabel[reads.function(ofBody: call.body)][row] where !reads.rowsUnlikeOthersOfLabel.contains(called - row + other) {
				guard reads.handSameValue(call.answers[row], call.answers[other], in: caller) else {
					reads.rowsUnlikeOthersOfLabel.insert(called)
					return true
				}
			}
			return false
		}
	}

	/// Whether `answer` and `other` find one value in the function `function`, as far as `findRowsUnlikeOthersOfTheirLabel()` knows.
	private func handSameValue(_ answer: TypeBody.Answer, _ other: TypeBody.Answer, in function: Int) -> Bool {
		if answer == other {
			true
		} else if case let .row(row) = answer, case let .row(otherRow) = other {
			otherRowsOfLabel[function][Int(row)].contains(Int(otherRow))
				&& !rowsUnlikeOthersOfLabel.contains(index(ofRow: row, in: function))
				&& !rowsUnlikeOthersOfLabel.contains(index(ofRow: otherRow, in: function))
		} else {
			false
		}
	}

	/// The items that declare a `LazilyInstantiated` whose value a `@Sendable` function reads too, so that two threads may read
	/// it first at once: the function that declares one creates the value in a `Dependency.sharedLazyValueType`, which that
	/// function captures, and the declared wrapper takes the value from it.
	private(set) var itemsSharingCreation = Set<LoopMember>()

	/// The calls that create the values of `itemsSharingCreation`.
	private(set) var callsSharingCreation = Set<TypeCodeCall>()

	/// The functions that create the values of `itemsSharingCreation`, and those that they call.
	private(set) var functionsMakingSharedValues = Set<Int>()

	/// Whether a `@Sendable` function may capture a lazy value as the root’s types declare it, found before
	/// `itemsSharingCreation` is: SafeDI refuses the root all the same.
	private var mayCaptureDeclaredWrapper = false

	/// A call that hands a lazy value on.
	private struct HandingOfLazyValue {
		let caller: Int
		let answer: TypeBody.Answer
		/// The row of the caller’s that the value is, by its index in `rows`.
		let rowAbove: Int?
		/// The row that takes the value, by its index in `rows`, or `nil` where the call is written in place.
		let rowTaken: Int?
		/// Whether a type declares the value as a plain one.
		let isDeclaredLazy: Bool
		/// Whether a `@Sendable` function captures the value for the call.
		let isCaptured: Bool
	}

	/// Finds the lazy values that a type declares as plain ones and that a `@Sendable` function captures
	/// (`itemsSharingCreation`), and answers the rows again where there are any.
	///
	/// A function takes such a value in what creates it only where each of its calls has that to hand: every call’s value goes
	/// back to an item that makes a wrapper, or is in a `Sendable` one. A value that the root is forwarded has none.
	///
	/// It visits each lazy value that a call hands on once down from what no item makes, and once up from what is captured.
	private mutating func shareCreationsOfLazyValues() {
		guard rows.contains(where: { $0.form.isSuperset(of: [.exists, .isLazy, .isDeclaredLazy]) }), mayCaptureNonSendableWrapper() else { return }
		var handings = [HandingOfLazyValue]()
		var handingsByRowAbove = [Int: [Int]]()
		var handingsByRowTaken = [Int: [Int]]()
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			for call in bodies[function.body].calls {
				let called = call.isInPlace ? nil : functions[self.function(ofBody: call.body)].firstRow
				rowSteps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					let form = form(of: answer, given: call.forms[row], in: caller)
					guard form.isSuperset(of: [.exists, .isLazy]) else { continue }
					let handing = HandingOfLazyValue(
						caller: caller,
						answer: answer,
						rowAbove: indexOfRow(answering: answer, in: caller),
						rowTaken: called.map { $0 + row },
						isDeclaredLazy: form.contains(.isDeclaredLazy),
						isCaptured: call.isInSendableFunction || called == nil && bodies[Int(call.body)].rows[row].isCaptured,
					)
					if let above = handing.rowAbove {
						handingsByRowAbove[above, default: []].append(handings.count)
					}
					if let taken = handing.rowTaken {
						handingsByRowTaken[taken, default: []].append(handings.count)
					}
					handings.append(handing)
				}
			}
		}
		var rowsOfOtherValues = Set<Int>()
		var toVisit = [Int]()
		for handing in handings where handing.isDeclaredLazy && handing.rowAbove == nil && !makesWrapper(handing.answer, in: handing.caller) {
			if let taken = handing.rowTaken, rowsOfOtherValues.insert(taken).inserted {
				toVisit.append(taken)
			}
		}
		while let row = toVisit.popLast() {
			for index in handingsByRowAbove[row] ?? [] {
				rowSteps += 1
				if let taken = handings[index].rowTaken, rowsOfOtherValues.insert(taken).inserted {
					toVisit.append(taken)
				}
			}
		}
		/// Has the function that `handing` calls from take the value in what creates it, or declare it so.
		func share(_ handing: HandingOfLazyValue) {
			if let above = handing.rowAbove {
				guard !rows[above].sharesCreation, !rowsOfOtherValues.contains(above) else { return }
				rows[above].sharesCreation = true
				toVisit.append(above)
			} else if case let .item(item) = handing.answer, makesWrapper(handing.answer, in: handing.caller) {
				itemsSharingCreation.insert(LoopMember(function: handing.caller, item: Int(item)))
			}
		}
		let rowsCaptured = rowsWhoseWrapperIsCaptured()
		guard !takeInstancesInMock(of: handings, byRowTaken: handingsByRowTaken, leavingOut: rowsOfOtherValues) else {
			clearFormsOfRows()
			answerRows()
			return
		}
		for function in functions {
			for row in function.firstRow..<(function.firstRow + bodies[function.body].rows.count) {
				if !function.takesRowsAsShared, rowsCaptured?.contains(row) ?? rows[row].isCaptured, rows[row].form.isSuperset(of: [.exists, .isLazy, .isDeclaredLazy]), !rowsOfOtherValues.contains(row) {
					rows[row].sharesCreation = true
				}
				if rows[row].sharesCreation {
					toVisit.append(row)
				}
			}
		}
		for handing in handings where handing.isCaptured && handing.isDeclaredLazy {
			share(handing)
		}
		while let row = toVisit.popLast() {
			for index in handingsByRowTaken[row] ?? [] where handings[index].isDeclaredLazy {
				rowSteps += 1
				share(handings[index])
			}
		}
		guard !itemsSharingCreation.isEmpty || rows.contains(where: \.sharesCreation) else { return }
		mayCaptureDeclaredWrapper = true
		findFunctionsMakingSharedValues()
		clearFormsOfRows()
		answerRows()
	}

	/// Has the functions of a mock that take a lazy value for a property that holds the value itself take its instance, which
	/// each caller reads as it calls them, as in 2.4.6. Only a function in which a `@Sendable` function captures the value does,
	/// so the functions around it keep the value lazy until they call it. It does so where that leaves no wrapper for a
	/// `@Sendable` function to capture, and a test may override how the value is built with a closure that isn’t `Sendable`.
	/// Nothing that creates the value for every thread could capture that closure: Swift 6.2 reports "capture of
	/// '__safeDI_leaf__overrides' with non-Sendable type '(() -> Leaf)?' in a '@Sendable' closure". Says whether it changed a row.
	///
	/// A mock that is forwarded a wrapper which such a function reads stays refused, as the app is.
	///
	/// No call reads a value before it is made: SafeDI refuses a type that receives a lazy value while that is being made, and
	/// hands it `nil` where it receives the value only if available.
	///
	/// It visits each of `handings` at most twice, once up to the rows and once from there to what makes their values.
	private mutating func takeInstancesInMock(of handings: [HandingOfLazyValue], byRowTaken handingsByRowTaken: [Int: [Int]], leavingOut rowsOfOtherValues: Set<Int>) -> Bool {
		guard functions.contains(where: { bodies[$0.body].mockConstruction.override != .none }) else { return false }
		let rowsCaptured = rowsCaptured(countingThoseAbove: false)
		var rowsOfValues = Set<Int>()
		var toVisit = [Int]()
		for function in functions where !function.takesRowsAsShared {
			for (row, held) in bodies[function.body].rows.enumerated() {
				let indexOfRow = function.firstRow + row
				guard rows[indexOfRow].form.isSuperset(of: [.exists, .isLazy, .isDeclaredLazy]) else { continue }
				if values[Int(held.value)].property.propertyType.isConstant {
					rowsOfValues.insert(indexOfRow)
				}
				if rowsCaptured.contains(indexOfRow) {
					toVisit.append(indexOfRow)
				}
			}
		}
		for handing in handings where handing.isCaptured && handing.isDeclaredLazy {
			guard let above = handing.rowAbove else { return false }
			toVisit.append(above)
		}
		var rowsVisited = Set<Int>()
		var rowsTakingInstance = [Int]()
		while let row = toVisit.popLast() {
			guard rowsVisited.insert(row).inserted else { continue }
			if rowsOfValues.contains(row) {
				rowsTakingInstance.append(row)
			} else {
				for index in handingsByRowTaken[row] ?? [] where handings[index].isDeclaredLazy {
					rowSteps += 1
					guard let above = handings[index].rowAbove else { return false }
					toVisit.append(above)
				}
			}
		}
		guard rowsOfOtherValues.isDisjoint(with: rowsTakingInstance) else { return false }
		rowsVisited.removeAll()
		toVisit = rowsTakingInstance
		var isAnyOverridden = false
		while let row = toVisit.popLast() {
			guard rowsVisited.insert(row).inserted else { continue }
			for index in handingsByRowTaken[row] ?? [] {
				rowSteps += 1
				if let above = handings[index].rowAbove {
					toVisit.append(above)
				} else if case let .item(item) = handings[index].answer {
					isAnyOverridden = isAnyOverridden || isOverriddenByPlainClosure(item, of: bodies[functions[handings[index].caller].body])
				}
			}
		}
		guard isAnyOverridden else { return false }
		for row in rowsTakingInstance {
			rows[row].takesInstance = true
		}
		return true
	}

	/// Whether the level’s function `function` reads `answer` out of a wrapper that carries what creates its lazy value for every
	/// thread (`TypeBody.Member.carriesSharedLazyValue`).
	func carriesSharedLazyValue(_ answer: TypeBody.Answer, in function: Int) -> Bool {
		if case let .field(member, field) = answer {
			bodies[functions[function].body].members[Int(member)].carriesSharedLazyValue[Int(field)]
		} else {
			false
		}
	}

	/// Finds the rows whose value is a wrapper that each of their calls reads out of a level that carries what creates its lazy
	/// value for every thread, or takes from such a row (`Row.holdsSharedLazyValue`). What an actor keeps can take that and no
	/// wrapper: Swift 6.2.3 reports “returning task-isolated 'ledger' as a 'sending' result risks causing data races”.
	///
	/// It reads each answer of the root’s calls once, and once more each call that hands on a row found to have another value.
	private mutating func findRowsHoldingSharedLazyValues() {
		guard functions.contains(where: { bodies[$0.body].members.contains { $0.carriesSharedLazyValue.contains(true) } }) else { return }
		var holding = Set<Int>()
		var rowsHandedOn = [Int: [Int]]()
		var others = [Int]()
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			for call in bodies[function.body].calls where !call.isInPlace {
				let called = functions[self.function(ofBody: call.body)]
				rowSteps += call.answers.count
				for row in call.answers.indices where values[Int(bodies[called.body].rows[row].value)].property.propertyType == .lazilyInstantiated {
					let taken = called.firstRow + row
					let answer = answer(toRow: row, handedBy: call, of: caller)
					if carriesSharedLazyValue(answer, in: caller), !called.takesRowsAsShared {
						holding.insert(taken)
					} else if let above = indexOfRow(answering: answer, in: caller), !called.takesRowsAsShared {
						holding.insert(taken)
						rowsHandedOn[above, default: []].append(taken)
					} else {
						others.append(taken)
					}
				}
			}
		}
		// A row that no call hands anything has nothing to hold: the root’s own, and those of a function each root shares.
		others += rowsHandedOn.keys.filter { !holding.contains($0) }.sorted()
		var visited = Set<Int>()
		while let other = others.popLast() {
			guard visited.insert(other).inserted else { continue }
			rowSteps += 1
			holding.remove(other)
			others += rowsHandedOn[other, default: []]
		}
		for row in holding where rows[row].exists && !rows[row].form.contains(.mayBeNil) {
			rows[row].holdsSharedLazyValue = true
		}
	}

	/// The rows, by their index in `rows`, whose wrapper a `@Sendable` function in or beneath the row’s function captures, or
	/// `nil` where that is each captured one (`Row.isCaptured`), since no row takes the instance of a wrapper
	/// (`takeInstancesReadAlready(in:)`). Where a function captures only such an instance, no other thread reads the wrapper.
	///
	/// It follows what `TypeBodies` follows to find `TypeBody.Row.isCaptured`, but stops at a row that takes the instance. It
	/// visits each answer of the root’s calls once.
	private mutating func rowsWhoseWrapperIsCaptured() -> Set<Int>? {
		guard rows.contains(where: \.takesInstance) else { return nil }
		return rowsCaptured(countingThoseAbove: true)
	}

	/// Whether what a test may override the building of `item` of `body` with holds a closure that isn’t `@Sendable`. A type with a
	/// configuration of its own is overridden by that, which is `Sendable` or not wherever it is built. The closure of another
	/// type is `@Sendable` in the configuration of a type that a `@Sendable` function builds, and for a property whose wrapper is
	/// `Sendable` or is sent to an actor.
	private func isOverriddenByPlainClosure(_ item: Int32, of body: TypeBody) -> Bool {
		let item = body.items[Int(item)]
		guard case let .built(built, _, _) = item.kind else { return false }
		let bodyBuilt = bodies[Int(built)]
		switch bodyBuilt.mockConstruction.override {
		case .none:
			return false
		case .configuration:
			return !hasSendableConfiguration(bodyBuilt)
		case .closure, .overridesOfCalledMock, .closureInPlaceOfCall:
			return !body.isSendable && !body.sendsArgumentsToActor && !item.property.propertyType.isSendable && (body.isRoot || !hasSendableConfiguration(body))
		}
	}

	/// Whether the configuration of the type that `body` builds is `Sendable`.
	private func hasSendableConfiguration(_ body: TypeBody) -> Bool {
		sendableConfigurationTypeNames.contains(body.scope.instantiable.concreteInstantiable.asSource)
	}

	/// The rows that a `@Sendable` function captures in the function that takes them and, where `countsThoseAbove` is `true`,
	/// those of its callers that only hand such a row its value, up to a row that takes the instance.
	private mutating func rowsCaptured(countingThoseAbove countsThoseAbove: Bool) -> Set<Int> {
		var callers = [[(function: Int, call: Int)]](repeating: [], count: functions.count)
		var captured = Set<Int>()
		var toVisit = [(function: Int, row: Int)]()
		func mark(_ answer: TypeBody.Answer, in function: Int) {
			let body = functions[function].body
			bodies.forEachRow(takenBy: answer, in: body) { taken in
				let holder = taken.body == body ? function : self.function(ofBody: Int32(taken.body))
				if captured.insert(functions[holder].firstRow + taken.row).inserted {
					toVisit.append((holder, taken.row))
				}
			}
		}
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			let body = bodies[function.body]
			rowSteps += body.reads.count
			for (position, call) in body.calls.enumerated() {
				rowSteps += call.answers.count
				if !call.isInPlace {
					callers[self.function(ofBody: call.body)].append((caller, position))
				}
				for (row, answer) in call.answers.enumerated() where body.captures(answer, for: call) || call.isInPlace && bodies[Int(call.body)].rows[row].isCaptured {
					mark(answer, in: caller)
				}
			}
			bodies.forEachAnswerCapturedOutsideCalls(in: function.body) { mark($0, in: caller) }
		}
		while countsThoseAbove, let (function, row) = toVisit.popLast() {
			guard !rows[functions[function].firstRow + row].takesInstance else { continue }
			for (caller, call) in callers[function] {
				rowSteps += 1
				mark(bodies[functions[caller].body].calls[call].answers[row], in: caller)
			}
		}
		return captured
	}

	/// Whether `answer` is an item of the function `function` that makes a lazy wrapper, rather than name one.
	private func makesWrapper(_ answer: TypeBody.Answer, in function: Int) -> Bool {
		let body = bodies[functions[function].body]
		guard case .type = body.kind, case let .item(item) = answer else { return false }
		return switch body.items[Int(item)].kind {
		case .built, .evaluated, .place: true
		case .alias, .keptByLoop, .unavailable: false
		}
	}

	private mutating func findFunctionsMakingSharedValues() {
		var toVisit = [Int]()
		for member in itemsSharingCreation {
			let body = functions[member.function].body
			guard case let .built(built, call, _) = bodies[body].items[member.item].kind else { continue }
			callsSharingCreation.insert(TypeCodeCall(caller: body, call: call))
			if !bodies[body].calls[Int(call)].isInPlace {
				toVisit.append(function(ofBody: built))
			}
		}
		while let next = toVisit.popLast() {
			guard functions[next].sharedName == nil, functionsMakingSharedValues.insert(next).inserted else { continue }
			rowSteps += bodies[functions[next].body].calls.count
			for call in bodies[functions[next].body].calls where !call.isInPlace {
				toVisit.append(function(ofBody: call.body))
			}
		}
	}

	/// Forgets the form of each row the root’s own calls answer, so that `answerRows()` finds it again.
	private mutating func clearFormsOfRows() {
		for function in functions where !function.takesRowsAsShared {
			for row in bodies[function.body].rows.indices {
				rows[function.firstRow + row].form = []
			}
		}
	}

	/// Whether some `@Sendable` function would capture a wrapper that is not `Sendable`: a builder or a lazy wrapper it reads
	/// itself, or a `LazilyInstantiated` it reads the instance of, which would be made before anything reads it. The build of
	/// a root that calls no shared function refuses it (`RootCaptures`).
	func mayCaptureNonSendableWrapper() -> Bool {
		guard !mayCaptureDeclaredWrapper else { return true }
		for (caller, function) in functions.enumerated() {
			let body = bodies[function.body]
			for (row, held) in body.rows.enumerated() {
				let answer = rows[function.firstRow + row]
				if answer.exists, answer.isCaptured, values[Int(held.value)].property.propertyType.isNonSendableWrapper {
					return true
				}
			}
			for call in body.calls {
				let firstRow = call.isInPlace ? nil : functions[self.function(ofBody: call.body)].firstRow
				for (row, answer) in call.answers.enumerated() {
					// What takes the instance would capture the wrapper: a value that a loop takes so is outside it still captured.
					let isCapturedBeneath = firstRow.map { rows[$0 + row].isCaptured && (rows[$0 + row].form.contains(.isLazy) || rows[$0 + row].takesInstance) } ?? bodies[Int(call.body)].rows[row].isCaptured
					let isWrapper = values[Int(bodies[Int(call.body)].rows[row].value)].property.propertyType.isNonSendableWrapper
					let form = form(of: answer, given: call.forms[row], in: caller)
					if call.isInSendableFunction, isWrapper, form.contains(.exists) {
						return true
					} else if form.contains(.isDeclaredLazy), call.isInSendableFunction || isCapturedBeneath {
						return true
					}
				}
			}
		}
		return false
	}

	/// Finds the levels that the root reads of what it is forwarded, and which of its uses of levels read one and the same: those
	/// that go through the same stored members from the same value. None of a root that an `actor` has a part in, since Swift
	/// 6.2 lets an actor’s initializer take nothing that reads a level which a function captures (“sending 'midBuilder' risks
	/// causing data races”).
	///
	/// It visits each use of the root's once, with the members it goes through, and none where the root is forwarded nothing
	/// or declares no function that could capture a level.
	private mutating func findLevelsOfRoot() {
		let root = bodies[functions[0].body]
		guard functions.count > 1, !root.forwarded.isEmpty, !root.levelUses.isEmpty, root.scope.instantiable.declarationType != .actorType,
		      !functions.contains(where: { bodies[$0.body].constructsActor || bodies[$0.body].isBeneathActor })
		else { return }
		// Each begins with the name of what the initializer takes, `__safeDI_…`, as no label does, so nothing that a function binds
		// hides it. Another parameter may be spelled so.
		var namesTaken = root.ownNames
		var levelsByWay = [WayOfRoot: Int]()
		for (index, use) in root.levelUses.enumerated() {
			rowSteps += 1 + use.way.count
			guard let steps = use.storedMembersRead, let last = steps.last, case let .forwarded(position) = use.answer, root.name(ofForwarded: Int(position)) == root.boundName(ofForwarded: Int(position)) else { continue }
			let way = WayOfRoot(forwarded: position, steps: steps.map { WayOfRoot.Step(level: $0.scopeEnum.key, position: $0.position) })
			if let level = levelsByWay[way] {
				levelsOfRootByUse[Int32(index)] = level
			} else {
				let label = ([root.boundName(ofForwarded: Int(position))] + steps.map { $0.scopeEnum.cases[$0.position].name }).joined(separator: "_")
				let name = InventedName(.level, of: label).free(where: namesTaken.contains)
				namesTaken.insert(name)
				levelsByWay[way] = levelsOfRoot.count
				levelsOfRootByUse[Int32(index)] = levelsOfRoot.count
				levelsOfRoot.append(LevelOfRoot(use: Int32(index), name: name, isSendable: last.scopeEnum.key.isSendable))
			}
		}
	}

	/// The names that the root binds the levels under that some function captures.
	var namesOfLevelsCaptured: Set<String> {
		Set(levelsOfRootCaptured.map { levelsOfRoot[$0].name })
	}

	/// The level that the root's use `use` of a level reads under the name the root binds it under, where some function captures it.
	func levelCaptured(readBy use: Int32) -> LevelOfRoot? {
		levelsOfRootByUse[use].flatMap { levelsOfRootCaptured.contains($0) ? levelsOfRoot[$0] : nil }
	}

	/// The name that a function captures the root's value `value` under, counted as `Row.capturedValue` is.
	func name(ofRootValue value: Int) -> String {
		let root = bodies[functions[0].body]
		return if value < root.items.count {
			root.name(of: root.items[value].property)
		} else if value < root.items.count + root.forwarded.count {
			root.name(ofForwarded: value - root.items.count, isHandedOn: true)
		} else {
			levelsOfRoot[value - root.items.count - root.forwarded.count].name
		}
	}

	/// Finds the rows whose value every call takes from one value of the root's, which the function captures in place of
	/// taking. Which value it is follows from what answers each call, never from a label. The function is declared after the
	/// value, so each of its calls is too, and no name of its own hides the value's: the root declares every function itself,
	/// so no other scope stands between them.
	///
	/// The look at the rows after it settles is one for each, and `settle` has counted each row a call hands on already.
	private mutating func findRootValues() {
		let root = bodies[functions[0].body]
		settle { reads, caller, call, row, called in
			guard reads.rows[called].exists, reads.rows[called].rootValue != Row.severalValues else { return false }
			let value: Int32
			// What a row takes the instance of, the function would capture as the wrapper.
			guard !reads.rows[called].takesInstance else {
				reads.rows[called].rootValue = Row.severalValues
				return true
			}
			switch reads.answer(toRow: row, handedBy: call, of: caller) {
			case let .item(index):
				value = caller == 0 && call.forms[row].isDisjoint(with: [.isOnlyWhereSet, .isBehindOverride]) ? index : Row.severalValues
			case let .forwarded(position):
				value = caller == 0 ? Int32(root.items.count) + position : Row.severalValues
			case let .row(above):
				let above = reads.rows[reads.index(ofRow: above, in: caller)]
				// A caller that has no value hands `nil`. What a shared function takes is no value it makes.
				value = above.exists && caller > 0 ? above.rootValue : Row.severalValues
			case let .level(use):
				value = caller == 0 && call.forms[row].isDisjoint(with: [.isOnlyWhereSet, .isBehindOverride]) ? reads.levelsOfRootByUse[use].map { Int32(root.items.count + root.forwarded.count + $0) } ?? Row.severalValues : Row.severalValues
			case .made, .nothing, .field, .handed, .notBoundYet:
				value = Row.severalValues
			}
			guard value != Row.noValue, value != reads.rows[called].rootValue else { return false }
			reads.rows[called].rootValue = reads.rows[called].rootValue == Row.noValue ? value : Row.severalValues
			return true
		}
		traceRootValuesHandedBackToActors()
		let firstLevel = root.items.count + root.forwarded.count
		var rowsByLevel = [[Int]](repeating: [], count: levelsOfRoot.count)
		let namesOfItems = root.forwarded.isEmpty ? [] : Set(root.items.map { root.name(of: $0.property) })
		for function in functions.dropFirst() where function.sharedName == nil {
			let body = bodies[function.body]
			// A level's function hands its closure what the closure reads.
			if case .placeBuilder = body.kind {
				continue
			}
			for row in function.firstRow..<(function.firstRow + body.rows.count) where rows[row].rootValue >= 0 {
				let value = Int(rows[row].rootValue)
				if value >= firstLevel {
					let level = levelsOfRoot[value - firstLevel]
					if level.isSendable || !rows[row].isCaptured && !body.isSendable {
						rowsByLevel[value - firstLevel].append(row)
					}
					continue
				}
				let isForwarded = value >= root.items.count
				let property = isForwarded ? root.forwarded[value - root.items.count] : root.items[value].property
				let name = isForwarded ? root.name(ofForwarded: value - root.items.count, isHandedOn: true) : root.name(of: property)
				rowSteps += body.reads(ofRow: row - function.firstRow).count
				let itemStoodInFor = Self.item(of: body, bindingAgain: property, named: name, readThroughRow: row - function.firstRow)
				guard rows[row].madeMember == nil, !rows[row].takesMaker, !rows[row].isReadByClosureForActor, isForwarded ? !namesOfItems.contains(name) : value < function.firstRootItem, itemStoodInFor != nil || !body.ownNames.contains(name), !body.isSendable || !property.propertyType.isNonSendableWrapper || property.propertyType.isConstant, isForwarded || !itemsSharingCreation.contains(LoopMember(function: 0, item: value)) else { continue }
				rows[row].capturedValue = value
				rows[row].itemStoodInFor = itemStoodInFor
				if isForwarded {
					forwardedPositionsCaptured.insert(value - root.items.count)
				}
			}
		}
		// A level that one function alone takes stays its parameter: the constant would only add a line.
		for (level, rowsOfLevel) in rowsByLevel.enumerated() where rowsOfLevel.count > 1 {
			for row in rowsOfLevel {
				rows[row].capturedValue = firstLevel + level
			}
			levelsOfRootCaptured.insert(level)
		}
		takeWrappersCapturedFromRoot()
	}

	/// A value that a library’s level hands back: one that the library was handed under `label` by whoever calls it.
	private struct ValueOfLevel: Hashable {
		let function: Int
		let label: String
	}

	/// Has the functions around an `actor` capture the root’s value where every way hands them that one value and some way hands
	/// it back in a library’s lazy wrapper. The value exists before the function is declared, so nothing is made earlier.
	///
	/// In a loop through several libraries, a library that is handed `lamp` hands it on to its places in a `LazilyInstantiated`
	/// that it makes itself. A function that takes the wrapper takes it as a closure, and the level that an `actor`’s initializer
	/// takes would hold that closure: Swift 6.2 reports "sending value of non-Sendable type" in the Swift 6 language mode.
	///
	/// Asked only of a root with such a row. Each answer of a call is looked at once, each call of a level once for each label that
	/// it hands back, and each row once more than its value changes, which is twice at most.
	private mutating func traceRootValuesHandedBackToActors() {
		var rowsOfActors = [Int]()
		for function in functions.dropFirst() where function.sharedName == nil && bodies[function.body].constructsActor {
			rowsOfActors += bodies[function.body].rows.indices.map { function.firstRow + $0 }.filter { row in
				rows[row].rootValue == Row.severalValues && rows[row].form.isSuperset(of: [.exists, .isLazy, .isNotSendableWrapper]) && !rows[row].form.contains(.isDeclaredLazy)
			}
		}
		guard !rowsOfActors.isEmpty else { return }
		let root = bodies[functions[0].body]
		var callsByCalled = [[(caller: Int, call: TypeBody.Call)]](repeating: [], count: functions.count)
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			for call in bodies[function.body].calls where !call.isInPlace {
				rowSteps += 1
				callsByCalled[self.function(ofBody: call.body)].append((caller, call))
			}
		}
		// The rows, and after them what levels hand back, in the order found.
		var values = [Int32](repeating: Row.noValue, count: rows.count)
		var indexByValueOfLevel = [ValueOfLevel: Int]()
		var valuesOfLevelsToVisit = [ValueOfLevel]()
		var handedOnBy = [Int: [Int]]()
		var changed = [Int]()
		func merge(_ value: Int32, into index: Int) {
			guard value != Row.noValue, values[index] != value, values[index] != Row.severalValues else { return }
			values[index] = values[index] == Row.noValue ? value : Row.severalValues
			changed.append(index)
		}
		func index(of value: ValueOfLevel) -> Int {
			if let index = indexByValueOfLevel[value] {
				return index
			} else {
				let index = values.count
				values.append(Row.noValue)
				indexByValueOfLevel[value] = index
				valuesOfLevelsToVisit.append(value)
				return index
			}
		}
		for (called, calls) in callsByCalled.enumerated() {
			for (caller, call) in calls {
				for row in call.answers.indices {
					rowSteps += 1
					let taken = functions[called].firstRow + row
					let answer = answer(toRow: row, handedBy: call, of: caller)
					if functions[called].takesRowsAsShared || rows[taken].takesInstance {
						merge(Row.severalValues, into: taken)
					} else if case let .item(item) = answer, caller == 0, call.forms[row].subtracting(.isNotSendableWrapper) == .exists {
						let isValueOfRow = self.values[Int(bodies[functions[called].body].rows[row].value)].property == root.items[Int(item)].property
						merge(isValueOfRow ? item : Row.severalValues, into: taken)
					} else if case let .field(member, field) = answer, let label = labelOfParameter(field, ofMember: member, handedToLevelOf: caller) {
						handedOnBy[index(of: .init(function: caller, label: label)), default: []].append(taken)
					} else if let above = indexOfRow(answering: answer, in: caller), rows[above].exists {
						handedOnBy[above, default: []].append(taken)
					} else {
						merge(Row.severalValues, into: taken)
					}
				}
			}
		}
		while let value = valuesOfLevelsToVisit.popLast() {
			let handedBack = index(of: value)
			for (caller, call) in callsByCalled[value.function] {
				rowSteps += 1
				let body = bodies[functions[caller].body]
				switch body.kind {
				case .libraryCall:
					if let read = body.reads.first(where: { self.values[Int($0.value)].property.label == value.label }), case let .row(row) = read.answer {
						handedOnBy[self.index(ofRow: row, in: caller), default: []].append(handedBack)
					} else {
						merge(Row.severalValues, into: handedBack)
					}
				case .level:
					let member = body.members[Int(call.spot)]
					if let field = member.fields.firstIndex(where: { $0.label == value.label }), !member.fieldsAreParameters[field] {
						merge(Row.severalValues, into: handedBack)
					} else {
						handedOnBy[index(of: .init(function: caller, label: value.label)), default: []].append(handedBack)
					}
				case .type, .placeBuilder:
					merge(Row.severalValues, into: handedBack)
				}
			}
		}
		while let index = changed.popLast() {
			for taken in handedOnBy[index] ?? [] {
				rowSteps += 1
				merge(values[index], into: taken)
			}
		}
		let valuesTaken = Set(rowsOfActors.map { values[$0] }.filter { $0 >= 0 })
		for row in rows.indices where valuesTaken.contains(values[row]) {
			rows[row].rootValue = values[row]
			rows[row].form = .exists
		}
	}

	/// The label of the field `field` of the member `member` of the level that `function` makes, where it is a parameter that the
	/// library was handed.
	private func labelOfParameter(_ field: Int32, ofMember member: Int32, handedToLevelOf function: Int) -> String? {
		let handed = bodies[functions[function].body].members[Int(member)]
		return handed.fieldsAreParameters.indices.contains(Int(field)) && handed.fieldsAreParameters[Int(field)] ? handed.fields[Int(field)].label : nil
	}

	/// Has the function of an `actor` take a plain `LazilyInstantiated` where a function that hands it one captures the root’s,
	/// or takes it as such a function does. The value stays lazy, as in 2.4.6, and so the compiler refuses the `actor` in the
	/// Swift 6 language mode. With a `SendableLazilyInstantiated` the caller would have to read the value to make one.
	///
	/// Grows with the answers of the calls: `settle` looks at each again only where a row changed, and each row changes once. It is
	/// asked only of a root in which a function captures such a wrapper.
	private mutating func takeWrappersCapturedFromRoot() {
		let isTaken = { (row: Row) in
			(row.capturedValue != nil || row.takesWrapperCapturedFromRoot) && row.form.isSuperset(of: [.isLazy, .isNotSendableWrapper])
		}
		for row in rows.indices where rows[row].isCapturedByActor && rows[row].form.contains(.isLazy) {
			if capturesPlainWrapper(rows[row]) {
				// The functions around it capture the wrapper too, so none makes a `Sendable` one.
				rows[row].takesWrapperCapturedFromRoot = true
				rows[row].form.insert(.isNotSendableWrapper)
			}
		}
		guard rows.contains(where: isTaken) else { return }
		settle { reads, caller, call, row, called in
			guard reads.rows[called].isCapturedByActor, !reads.rows[called].takesWrapperCapturedFromRoot, reads.rows[called].form.contains(.isLazy),
			      let above = reads.indexOfRow(answering: reads.answer(toRow: row, handedBy: call, of: caller), in: caller), isTaken(reads.rows[above])
			else { return false }
			reads.rows[called].takesWrapperCapturedFromRoot = true
			reads.rows[called].form.insert(.isNotSendableWrapper)
			return true
		}
	}

	// MARK: Values read where they are bound

	/// Has the functions that call a library, or build what a library’s places hold, capture each value that `isToRead` names, by
	/// its index among the module’s, in place of taking a parameter, which would name the value’s type (`ValuesReadWhereBound`).
	mutating func readWhereBound(valuesWhere isToRead: (_ value: Int32) -> Bool) {
		guard let found = ValuesReadWhereBound.find(in: self, valuesWhere: isToRead) else { return }
		for row in found.rows {
			rows[row].isReadWhereBound = true
		}
		functionsNotSendable.formUnion(found.functionsNotSendable)
		valuesReadWhereBound = found
	}

	// MARK: Builders shared with an actor

	/// Finds the builders that a place an `actor` keeps the object of (`TypeBody.isBeneathActor`) reads from the code around it.
	///
	/// The code that made such a builder may keep it, and a builder that isn’t `Sendable` may still be shared: what it makes is
	/// new at each call, unless the function it calls reads a value from around it. So the place says nothing of the builder,
	/// and Swift checks what the builder’s function reads where the builder is made (`RootCode.shared(_:erasedTo:withActor:at:in:)`).
	///
	/// It visits each builder and each row on the way to one once, and each answer to such a row.
	private mutating func findBuildersSharedWithActors() {
		var answers = [(function: Int, answer: TypeBody.Answer)]()
		func visit(_ call: TypeBody.Call, of caller: Int, in reads: RootReads) {
			for (row, held) in reads.bodies[Int(call.body)].rows.enumerated() where reads.isPlainBuilder(held) {
				answers.append((caller, call.answers[row]))
			}
		}
		for (level, function) in functions.enumerated() where bodies[function.body].isBeneathActor {
			for call in bodies[function.body].calls {
				rowSteps += call.answers.count
				visit(call, of: level, in: self)
			}
		}
		guard !answers.isEmpty else { return }
		var callsByFunction = [[(caller: Int, call: Int)]](repeating: [], count: functions.count)
		for (caller, function) in functions.enumerated() {
			rowSteps += bodies[function.body].calls.count
			for (index, call) in bodies[function.body].calls.enumerated() where !call.isInPlace {
				callsByFunction[self.function(ofBody: call.body)].append((caller, index))
			}
		}
		var rowsVisited = Set<Int>()
		while let (function, answer) = answers.popLast() {
			rowSteps += 1
			let body = bodies[functions[function].body]
			switch answer {
			case let .item(item), let .made(item):
				guard case let .built(_, call, _) = body.items[Int(item)].kind, buildersSharedWithActors.insert(LoopMember(function: function, item: Int(item))).inserted else { continue }
				rowSteps += body.calls[Int(call)].answers.count
				visit(body.calls[Int(call)], of: function, in: self)
			case let .row(row):
				guard rowsVisited.insert(index(ofRow: row, in: function)).inserted else { continue }
				answers += callsByFunction[function].map { ($0.caller, bodies[functions[$0.caller].body].calls[$0.call].answers[Int(row)]) }
			case .forwarded, .field, .handed, .level, .nothing, .notBoundYet:
				continue
			}
		}
	}

	/// Finds the functions that an `actor` may run: each that forms a level whose places the `actor` keeps the objects of
	/// (`TypeBody.isBeneathActor`), each that makes what a builder shared with it gives, and all that those call.
	///
	/// It visits each such function once, with its calls.
	private mutating func findFunctionsRunByActors() {
		var toVisit = functions.indices.filter { bodies[functions[$0].body].isBeneathActor }
		toVisit += buildersSharedWithActors.compactMap { builder in
			guard case let .built(built, _, _) = bodies[functions[builder.function].body].items[builder.item].kind else { return nil }
			return function(ofBody: built)
		}
		while let function = toVisit.popLast() {
			guard functionsRunByActors.insert(function).inserted else { continue }
			let calls = bodies[functions[function].body].calls
			rowSteps += 1 + calls.count
			toVisit += calls.filter { !$0.isInPlace }.map { self.function(ofBody: $0.body) }
		}
	}

	/// Finds the rows whose value code outside an `actor` may keep: one that the root's code binds, one handed on by a member
	/// whose level its library gives an `actor` (`SeamSignature.ScopeEnum.Case.isLevelSentToActor`), whichever library the value
	/// comes from, one that a closure reads which fills a place of another library whose level leads to an `actor`, and one
	/// that the level of an `actor` takes: what stands around that `actor` made the value, be it an `actor` too.
	///
	/// At every other member the library's own code holds the value and what the member returns together, and Swift checks there
	/// that the `actor` which takes the one gives nobody the other. A function that takes such a value takes it as a plain
	/// parameter, which Swift would refuse to share with the `actor` though nobody else has it: a value that the `actor`, or what
	/// it builds, makes itself.
	///
	/// Asked only where an `actor` runs a function of the root's. It visits each answer of each call once, and each row found
	/// with the answers it gives.
	private mutating func findRowsKeptOutsideActors() {
		guard !functionsRunByActors.isEmpty else { return }
		let functionsLeadingToActors = functionsLeadingToActors()
		var rowsFound = [Int]()
		var rowsAnswered = [Int: [Int]]()
		for (caller, function) in functions.enumerated() {
			let body = bodies[function.body]
			for call in body.calls where !call.isInPlace {
				let called = self.function(ofBody: call.body)
				let givesLevelToActor = body.givesLevelToActor(at: Int(call.spot)) || bodies[Int(call.body)].isLevelOfActorsPlaces || call.within.contains { functionsLeadingToActors.contains(self.function(ofBody: body.calls[Int($0)].body)) }
				rowSteps += call.answers.count + call.within.count
				for (row, answer) in call.answers.enumerated() {
					let taken = index(ofRow: Int32(row), in: called)
					switch answer {
					case .item, .made, .forwarded, .handed:
						rowsFound.append(taken)
					case .field:
						if givesLevelToActor {
							rowsFound.append(taken)
						}
					case let .row(row):
						if givesLevelToActor {
							rowsFound.append(taken)
						} else {
							rowsAnswered[index(ofRow: row, in: caller), default: []].append(taken)
						}
					case .level, .nothing, .notBoundYet:
						continue
					}
				}
			}
		}
		while let row = rowsFound.popLast() {
			guard rowsKeptOutsideActors.insert(row).inserted else { continue }
			let answered = rowsAnswered[row] ?? []
			rowSteps += 1 + answered.count
			rowsFound += answered
		}
	}

	/// The functions of levels that a library gives an `actor` (`TypeBody.isLevelOfActor`) or that fill the places of one beneath
	/// an `actor` (`TypeBody.isLevelOfActorsPlaces`), and of the levels that lead to one. It visits each call of a level once, and
	/// once more backwards from such a level.
	private mutating func functionsLeadingToActors() -> Set<Int> {
		var found = Set<Int>()
		var toVisit = [Int]()
		var callers = [Int: [Int]]()
		for (caller, function) in functions.enumerated() where bodies[function.body].formsLevel {
			let body = bodies[function.body]
			if body.isLevelOfActor || body.isLevelOfActorsPlaces {
				toVisit.append(caller)
			}
			rowSteps += 1 + body.calls.count
			for call in body.calls where !call.isInPlace {
				callers[self.function(ofBody: call.body), default: []].append(caller)
			}
		}
		while let function = toVisit.popLast() {
			guard found.insert(function).inserted else { continue }
			let callersOfFunction = callers[function] ?? []
			rowSteps += 1 + callersOfFunction.count
			toVisit += callersOfFunction
		}
		return found
	}

	/// Whether code outside an `actor` may keep the value that `function` takes as its row `row`.
	func mayBeKeptOutsideActor(row: Int32, of function: Int) -> Bool {
		rowsKeptOutsideActors.contains(index(ofRow: row, in: function))
	}

	/// Finds the rows of functions that an `actor` may run whose lazy wrapper a closure captures, which what the function makes
	/// keeps: that of a builder or of another lazy value, or a member of a library's level. Every other read takes the instance
	/// out of the wrapper before the function returns.
	///
	/// It visits each use of such a row once, and each row found with those that are handed on to it.
	private mutating func findRowsWhoseWrapperIsKept() {
		var rowsFound = [Int]()
		var rowsHandedOn = [Int: [Int]]()
		for function in functionsRunByActors {
			let body = bodies[functions[function].body]
			for row in body.rows.indices where rows[functions[function].firstRow + row].form.contains(.isLazy) {
				let taken = functions[function].firstRow + row
				rowSteps += 1 + body.reads(ofRow: row).count + body.uses(ofRow: row).count
				if body.formsLevel || body.reads(ofRow: row).contains(where: { body.isReadLater(at: body.reads[Int($0)].spot) }) {
					rowsFound.append(taken)
				}
				for use in body.uses(ofRow: row) {
					let call = body.calls[Int(use.call)]
					if body.isReadLater(at: call.spot) {
						rowsFound.append(taken)
					} else if !call.isInPlace {
						rowsHandedOn[index(ofRow: use.row, in: self.function(ofBody: call.body)), default: []].append(taken)
					}
				}
			}
		}
		while let row = rowsFound.popLast() {
			guard rowsWhoseWrapperIsKept.insert(row).inserted else { continue }
			let above = rowsHandedOn[row] ?? []
			rowSteps += 1 + above.count
			rowsFound += above
		}
	}

	/// Whether an `actor` may keep the lazy wrapper that holds what `call`, of the member at `spot` of a level's function or of a
	/// builder that the function `function` makes, hands the called body's row `row`. Else what is made takes the instance.
	func mayActorKeepWrapper(handedBy call: TypeBody.Call, atRow row: Int, forItemAt spot: Int, of function: Int) -> Bool {
		!bodies[functions[function].body].placesBuiltWithActor.contains(Int32(spot))
			|| !call.isInPlace && rowsWhoseWrapperIsKept.contains(index(ofRow: Int32(row), in: self.function(ofBody: call.body)))
	}

	/// Finds the rows that take a closure which returns a `LazilyInstantiated`, and not the wrapper: where a call of the function
	/// has only an instance to hand, or another wrapper, the wrapper is made anew. A `LazilyInstantiated` has no lock, and what the
	/// function builds may be many objects that are used on several threads: actors, or classes whose author says that each is safe.
	/// None of them knows of a wrapper that generated code made, so no two may read the same one. The closure is called where
	/// the value is read, and each reader has a wrapper of its own around the value that is there.
	///
	/// Every function between the one whose call makes the wrapper and the one that reads it hands the closure on, however many
	/// types lie between. A wrapper that a user’s code declares, or a library hands, is one for all of them in any case, and a
	/// `SendableLazilyInstantiated` has a lock.
	///
	/// A function that the module’s mocks share says itself which of its rows take one (`SharedFunction.rows`), and what the root
	/// hands such a row is handed on in the same way.
	///
	/// It visits each row once with the calls of its function, and each row that such a wrapper reaches with the calls that hand
	/// it on.
	private mutating func findWrappersMadeForEachReader() {
		guard rows.contains(where: \.isPlainWrapperTaken) else { return }
		rowSteps += rows.count
		var rowsHandedOnTo = [Int: [Int]]()
		var rowsHandedNewWrapper = rows.indices.filter { rows[$0].isWrapperReturnedByClosure }
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			for call in bodies[function.body].calls where !call.isInPlace {
				let called = self.function(ofBody: call.body)
				rowSteps += 1 + call.answers.count
				for row in call.answers.indices where rows[functions[called].firstRow + row].isPlainWrapperTaken {
					let taken = functions[called].firstRow + row
					let answer = answer(toRow: row, handedBy: call, of: caller)
					if !rows[taken].takesWrapperAsItIs(of: form(of: answer, given: call.forms[row], in: caller)) {
						rowsHandedNewWrapper.append(taken)
					} else if let above = indexOfRow(answering: answer, in: caller), rows[above].isPlainWrapperTaken {
						rowsHandedOnTo[above, default: []].append(taken)
					}
				}
			}
		}
		var rowsReturnedByClosure = Set<Int>()
		while let taken = rowsHandedNewWrapper.popLast() {
			guard rowsReturnedByClosure.insert(taken).inserted else { continue }
			rows[taken].isWrapperReturnedByClosure = true
			returnsWrappersByClosure = true
			let handedOnTo = rowsHandedOnTo[taken] ?? []
			rowSteps += 1 + handedOnTo.count
			rowsHandedNewWrapper += handedOnTo
		}
	}

	/// Whether the value of `row` is itself a lazy wrapper that isn’t `Sendable`, which its reader takes as one.
	func isPlainWrapper(_ row: TypeBody.Row) -> Bool {
		let type = values[Int(row.value)].property.typeDescription.unwrapped.propertyType
		return type.isLazilyInstantiated && !type.isSendable
	}

	/// Whether the value of `row` is a builder that isn’t `Sendable`.
	func isPlainBuilder(_ row: TypeBody.Row) -> Bool {
		let type = values[Int(row.value)].property.propertyType
		return type.isAnyInstantiator && !type.isSendable
	}

	// MARK: Builders a function makes itself

	/// Finds the builders of a loop that a function which constructs an `actor` makes itself, as its first
	/// statements, in place of taking them as parameters.
	///
	/// Swift takes away what the initializer of an `actor` is handed, and with it all it was built of, unless that is
	/// `Sendable`. A function can give away what it made itself, and no plain parameter: Swift 6.2 reports "sending
	/// 'serviceBuilder' risks causing data races" in the Swift 6 language mode. SafeDI can't know what is `Sendable`, and making
	/// the value in the function asks for nothing: it is made as often and at the same moment as the caller would make it.
	///
	/// A function that makes a member of a loop another function binds is declared in that function, beside the loop, and so is
	/// each function that calls it.
	private mutating func findMembersMadeForActors() {
		let constructingActors = functions.indices.dropFirst().filter { functions[$0].sharedName == nil && bodies[functions[$0].body].handsValuesToActor }
		guard !constructingActors.isEmpty else { return }
		settle { reads, caller, call, row, called in
			guard reads.rows[called].exists else { return false }
			var isChanged = false
			let origin = reads.origin(of: call.answers[row], in: caller)
			if reads.rows[called].origin != .other, origin != .notAsked, origin != reads.rows[called].origin {
				reads.rows[called].origin = reads.rows[called].origin == .notAsked ? origin : .other
				isChanged = true
			}
			if !reads.rows[called].isHandedOtherValue, !reads.hasMaker(call.answers[row], in: caller) {
				reads.rows[called].isHandedOtherValue = true
				isChanged = true
			}
			return isChanged
		}
		var membersMade = Set<LoopMember>()
		var makingRows = [(function: Int, row: Int, member: LoopMember)]()
		for index in constructingActors {
			let body = bodies[functions[index].body]
			for (row, held) in body.rows.enumerated() {
				let taken = functions[index].firstRow + row
				guard case let .member(member) = rows[taken].origin, values[Int(held.value)].property.propertyType.isNonSendableWrapper else { continue }
				rows[taken].madeMember = member
				membersMade.insert(member)
				makingRows.append((index, taken, member))
			}
		}
		markRowsHandedMakers(of: constructingActors)
		leaveOutUnneededRows(of: membersMade)
		var toDeclareInside = [(function: Int, place: Place)]()
		var notSendable = [(function: Int, binding: Int)]()
		for (index, row, member) in makingRows where !rows[row].isUnneeded || rows[row].handsMakerOn {
			let binding = bodies[functions[member.function].body]
			if bodies[functions[index].body].isSendable, !binding.isMadeInSendableFunction(member.item) {
				notSendable.append((index, member.function))
			}
			if member.function > 0 {
				toDeclareInside.append((index, Place(function: member.function, item: Int(binding.items[member.item].loop))))
			}
		}
		guard !toDeclareInside.isEmpty else { return }
		var callers = [[Int]](repeating: [], count: functions.count)
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			for call in bodies[function.body].calls where !call.isInPlace {
				rowSteps += 1
				callers[self.function(ofBody: call.body)].append(caller)
			}
		}
		declareInside(toDeclareInside, callers: callers)
		leaveSendableOff(notSendable, callers: callers)
	}

	private func origin(of answer: TypeBody.Answer, in caller: Int) -> Origin {
		switch answer {
		case let .made(item):
			return .member(LoopMember(function: caller, item: Int(item)))
		case let .item(item):
			// What is bound beside the loop is one more builder of the member, which builds the same.
			return bodies[functions[caller].body].items[Int(item)].loop >= 0 ? .member(LoopMember(function: caller, item: Int(item))) : .other
		case let .row(row):
			let above = rows[index(ofRow: row, in: caller)]
			// A caller that has no value hands `nil`.
			return above.exists ? above.origin : .other
		case .forwarded, .field, .handed, .level, .nothing, .notBoundYet:
			return .other
		}
	}

	/// Whether the function `caller` can hand what makes the value of `answer`: the function that makes a member of a loop it
	/// binds, or what it is handed itself. It hands one that gives `nil` where it has no value.
	private func hasMaker(_ answer: TypeBody.Answer, in caller: Int) -> Bool {
		switch answer {
		case .made, .nothing:
			true
		case let .item(item):
			bodies[functions[caller].body].items[Int(item)].loop >= 0
		case let .row(row):
			// The function of a level only writes a construction, which has no statement before it that could make a value. A
			// function that mocks share takes its values in one form from each of them, and never what makes one.
			!bodies[functions[caller].body].formsLevel && !functions[caller].takesRowsAsShared && !rows[index(ofRow: row, in: caller)].isHandedOtherValue
		case .forwarded, .field, .handed, .level, .notBoundYet:
			false
		}
	}

	/// Marks each builder of a function that constructs an `actor` which the calls make in loops of several types, so that the
	/// function can make none of the members itself: it takes the function that makes the builder, and so does each function
	/// that only hands the builder on to it. Swift counts what such a parameter gives as the function's own, as it does what a
	/// function beside it gives, so nothing is asked about what is `Sendable`.
	///
	/// A function whose own type is no `actor`, and that hands the builder to none of the actors it constructs in place, keeps
	/// it as a parameter. Swift ties what a function returns to the functions it takes, so an `actor` that takes the result
	/// would be refused: "sending 'holder' risks causing data races". An actor can’t take the builder in anything else such a
	/// function makes either, since the function's own type holds that too. But it takes the function for a builder that another
	/// value is made of together with one an actor takes (`rowsTiedToActors(in:)`).
	private mutating func markRowsHandedMakers(of constructingActors: [Int]) {
		var toVisit = [(function: Int, row: Int32)]()
		for index in constructingActors where !functions[index].takesRowsAsShared {
			let body = bodies[functions[index].body]
			let isActor = body.scope.instantiable.declarationType == .actorType
			let builders = body.rows.indices.filter { row in
				let taken = rows[functions[index].firstRow + row]
				return taken.isParameter && !taken.isHandedOtherValue && values[Int(body.rows[row].value)].property.propertyType.isNonSendableWrapper
			}.map(Int32.init)
			let takenByActors = isActor ? builders : rowsTiedToActors(among: builders, in: index)
			toVisit += takenByActors.map { (index, $0) }
		}
		guard !toVisit.isEmpty else { return }
		var callers = [[(function: Int, call: Int)]](repeating: [], count: functions.count)
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			for (index, call) in bodies[function.body].calls.enumerated() where !call.isInPlace {
				rowSteps += 1
				callers[self.function(ofBody: call.body)].append((caller, index))
			}
		}
		while let (function, row) = toVisit.popLast() {
			let taken = index(ofRow: row, in: function)
			guard !rows[taken].takesMaker else { continue }
			rows[taken].takesMaker = true
			rowsTakingMakers.append((function, row))
			for (caller, call) in callers[function] {
				rowSteps += 1
				switch bodies[functions[caller].body].calls[call].answers[Int(row)] {
				case let .row(above):
					if rows[index(ofRow: above, in: caller)].exists {
						if rows[index(ofRow: above, in: caller)].madeMember == nil {
							rowsHandingMakersOn[taken, default: []].append(index(ofRow: above, in: caller))
							toVisit.append((caller, above))
						} else {
							rows[index(ofRow: above, in: caller)].handsMakerOn = true
							rowsHandedDeclaredMakers.insert(taken)
						}
					}
				case .item, .made:
					rowsHandedDeclaredMakers.insert(taken)
				case .forwarded, .field, .handed, .level, .nothing, .notBoundYet:
					break
				}
			}
		}
	}

	/// The rows `builders` of the function `function` whose value an `actor` takes that the function constructs in place, and those
	/// that stand beside one of them in a call. Swift counts all that one call takes as one from then on, so a builder that came as
	/// a parameter would keep the one beside it from the actor, also where what the call makes is `Sendable`: “sending
	/// 'serviceBuilder' risks causing data races” in Swift 6.2.3.
	///
	/// Each call is looked at once.
	private mutating func rowsTiedToActors(among builders: [Int32], in function: Int) -> [Int32] {
		var toVisit = builders.filter { isTakenByActor($0, of: function) }
		guard !toVisit.isEmpty else { return [] }
		let body = bodies[functions[function].body]
		var untied = Set(builders).subtracting(toVisit)
		var callsSeen = Set<Int32>()
		while !untied.isEmpty, let row = toVisit.popLast() {
			let uses = body.uses(ofRow: Int(row))
			rowSteps += uses.count
			for use in uses where callsSeen.insert(use.call).inserted {
				let answers = body.calls[Int(use.call)].answers
				rowSteps += answers.count
				for case let .row(other) in answers where untied.remove(other) != nil {
					toVisit.append(other)
				}
			}
		}
		return builders.filter { !untied.contains($0) }
	}

	/// Finds the functions that take what makes a value and need the value too: they read it, or hand it to a function that
	/// takes it. Swift warns about a constant nothing reads.
	private mutating func findValuesMadeByParameters() {
		for (function, row) in rowsTakingMakers {
			let body = bodies[functions[function].body]
			let uses = body.uses(ofRow: Int(row))
			rowSteps += uses.count
			rows[index(ofRow: row, in: function)].isMadeByParameter = !body.reads(ofRow: Int(row)).isEmpty || uses.contains { use in
				let call = body.calls[Int(use.call)]
				guard !call.isInPlace else { return true }
				let taken = rows[index(ofRow: use.row, in: self.function(ofBody: call.body))]
				return taken.isParameter && !taken.takesMaker
			}
		}
	}

	/// Finds the functions that take what makes a value for the initializer of an `actor` that takes the value itself, and those
	/// that hand it on to them. Then does the same for each value that only children of the actor take.
	///
	/// The work is one look at each use of such a value, and one at each call that hands on what makes it, for each of the two.
	private mutating func findMakersGivingValuesToActors() {
		mark(\.isGivenToActor, onMakersReaching: rowsTakingMakers.compactMap { function, row in
			isTakenByActor(row, of: function) ? index(ofRow: row, in: function) : nil
		})
		var takenByChildren = [Int]()
		var typesSeen = [Property: Set<TypeHandingValues>]()
		var spotsTakenByFunction = [Int: Set<Int32>]()
		for (function, row) in rowsTakingMakers where !rows[index(ofRow: row, in: function)].isGivenToActor {
			let spots = spotsTakenByFunction[function] ?? spotsTakenByActorsInPlace(in: function)
			spotsTakenByFunction[function] = spots
			let types = typesOfChildrenHandingToActor(row, of: function, takingInPlace: spots)
			guard !types.isEmpty else { continue }
			takenByChildren.append(index(ofRow: row, in: function))
			let value = values[Int(bodies[functions[function].body].rows[Int(row)].value)].property
			for type in types where typesSeen[value, default: []].insert(type).inserted {
				typesHandingValuesToActors[value, default: []].append(type)
			}
		}
		mark(\.isGivenToChildOfActor, onMakersReaching: takenByChildren)
		leaveOutTypesNoCallNames()
	}

	/// Finds the functions that run where a function makes a value for the initializer of an `actor` (`Row.isGivenToActor`): the
	/// one that makes the member of a loop, those that make what that member is handed, and all that these call.
	///
	/// It visits each call of the root’s once to find those members, and each function found once, with its calls.
	private mutating func findFunctionsMakingValuesForActors() {
		guard rowsTakingMakers.contains(where: { rows[index(ofRow: $0.row, in: $0.function)].isGivenToActor }) else { return }
		var membersToVisit = [LoopMember]()
		for (caller, function) in functions.enumerated() {
			for call in bodies[function.body].calls where !call.isInPlace {
				let called = self.function(ofBody: call.body)
				rowSteps += 1 + call.answers.count
				for (row, answer) in call.answers.enumerated() where rows[index(ofRow: Int32(row), in: called)].takesMaker && rows[index(ofRow: Int32(row), in: called)].isGivenToActor {
					if let member = memberMade(by: answer, in: caller) {
						membersToVisit.append(member)
					}
				}
			}
		}
		var functionsToVisit = [Int]()
		while let member = membersToVisit.popLast() {
			rowSteps += 1
			let body = bodies[functions[member.function].body]
			guard membersMadeForActors.insert(member).inserted, case let .built(built, call, _) = body.items[member.item].kind else { continue }
			let answers = body.calls[Int(call)].answers
			rowSteps += answers.count
			membersToVisit += answers.compactMap { memberMade(by: $0, in: member.function) }
			if !body.calls[Int(call)].isInPlace {
				functionsToVisit.append(function(ofBody: built))
			}
		}
		while let function = functionsToVisit.popLast() {
			guard functionsMakingValuesForActors.insert(function).inserted else { continue }
			let calls = bodies[functions[function].body].calls
			rowSteps += 1 + calls.count
			functionsToVisit += calls.filter { !$0.isInPlace }.map { self.function(ofBody: $0.body) }
		}
	}

	/// The member of a loop that the function `caller` makes for `answer`.
	private func memberMade(by answer: TypeBody.Answer, in caller: Int) -> LoopMember? {
		switch answer {
		case let .item(item), let .made(item):
			bodies[functions[caller].body].items[Int(item)].loop >= 0 ? LoopMember(function: caller, item: Int(item)) : nil
		case .forwarded, .field, .row, .handed, .level, .nothing, .notBoundYet:
			nil
		}
	}

	/// Leaves out the types that take a value where one of them is erased and no call says to whom it gives the value, as where
	/// each that hands it on gives it to an `actor` as well. The generated code names erased types by a constant, and Swift warns
	/// of one that nothing reads: “initialization of immutable value '__safeDI_takersOf_serviceBuilder' was never used”.
	private mutating func leaveOutTypesNoCallNames() {
		guard typesHandingValuesToActors.values.contains(where: { $0.contains { $0.eraser != nil } }) else { return }
		var valuesNamed = Set<Property>()
		for (function, row) in rowsTakingMakers {
			let taken = index(ofRow: row, in: function)
			if rows[taken].isGivenToChildOfActor, !rows[taken].isGivenToActor, rowsHandedDeclaredMakers.contains(taken) {
				valuesNamed.insert(values[Int(bodies[functions[function].body].rows[Int(row)].value)].property)
			}
		}
		rowSteps += rowsTakingMakers.count
		typesHandingValuesToActors = typesHandingValuesToActors.filter { value, types in
			valuesNamed.contains(value) || !types.contains { $0.eraser != nil }
		}
	}

	/// Marks the rows `taken`, and each that hands on what makes its value to one marked.
	private mutating func mark(_ mark: WritableKeyPath<Row, Bool>, onMakersReaching taken: [Int]) {
		var toVisit = taken
		while let row = toVisit.popLast() {
			guard !rows[row][keyPath: mark] else { continue }
			rows[row][keyPath: mark] = true
			let above = rowsHandingMakersOn[row] ?? []
			rowSteps += above.count
			toVisit += above
		}
	}

	/// The items of the function `function` that the actors it constructs in place take.
	private mutating func spotsTakenByActorsInPlace(in function: Int) -> Set<Int32> {
		let body = bodies[functions[function].body]
		guard body.handsValuesToActor else { return [] }
		var spots = Set<Int32>()
		for call in body.calls where call.isInPlace && bodies[Int(call.body)].scope.instantiable.declarationType == .actorType {
			rowSteps += call.answers.count
			for case let .item(spot) in call.answers {
				spots.insert(spot)
			}
		}
		return spots
	}

	/// The types of the children that the function `function` builds of the value of its row `row` and hands to an `actor`: every
	/// child of the actor it builds, or one of `spots`, which the actors it constructs in place take.
	private mutating func typesOfChildrenHandingToActor(_ row: Int32, of function: Int, takingInPlace spots: Set<Int32>) -> [TypeHandingValues] {
		let body = bodies[functions[function].body]
		let isActor = body.scope.instantiable.declarationType == .actorType
		let uses = body.uses(ofRow: Int(row))
		rowSteps += uses.count
		return uses.compactMap { use in
			let call = body.calls[Int(use.call)]
			guard isActor || spots.contains(call.spot) else { return nil }
			if !call.isInPlace {
				let taken = rows[index(ofRow: use.row, in: self.function(ofBody: call.body))]
				guard taken.isParameter, !taken.takesMaker else { return nil }
			}
			let item = body.items[Int(call.spot)]
			guard item.property.propertyType.isConstant else {
				return TypeHandingValues(type: item.property.typeDescription, eraser: nil)
			}
			let isErased = if case .built(_, _, isErased: true) = item.kind {
				true
			} else {
				false
			}
			return TypeHandingValues(type: bodies[Int(call.body)].scope.instantiable.concreteInstantiable, eraser: isErased ? item.property.typeDescription : nil)
		}
	}

	/// Whether the initializer of an `actor` that the function `function` calls takes the value of its row `row`, itself or in a
	/// level of a library's carriers: no such level that holds a plain builder is `Sendable`.
	private mutating func isTakenByActor(_ row: Int32, of function: Int) -> Bool {
		let body = bodies[functions[function].body]
		let uses = body.uses(ofRow: Int(row))
		rowSteps += uses.count
		let isActor = body.scope.instantiable.declarationType == .actorType
		return isActor && !body.reads(ofRow: Int(row)).isEmpty || uses.contains { use in
			let called = bodies[Int(body.calls[Int(use.call)].body)]
			return isActor && called.formsLevel || body.calls[Int(use.call)].isInPlace && called.scope.instantiable.declarationType == .actorType
		}
	}

	/// Marks each row of `members` that its function neither reads nor hands to a function that takes it, whether the function
	/// would take the member or make it: Swift warns about a constant nothing reads.
	private mutating func leaveOutUnneededRows(of members: Set<LoopMember>) {
		var handedBy = [Int: [Int]]()
		var needed = Set<Int>()
		var candidates = [Int]()
		for function in functions {
			let body = bodies[function.body]
			for row in body.rows.indices {
				let taken = function.firstRow + row
				guard case let .member(member) = rows[taken].origin, members.contains(member), !rows[taken].takesMaker else { continue }
				candidates.append(taken)
				if !body.reads(ofRow: row).isEmpty {
					needed.insert(taken)
				}
				for use in body.uses(ofRow: row) {
					rowSteps += 1
					let call = body.calls[Int(use.call)]
					if call.isInPlace {
						needed.insert(taken)
					} else {
						let called = index(ofRow: use.row, in: self.function(ofBody: call.body))
						if rows[called].exists, rows[called].madeMember == nil, !rows[called].takesMaker {
							handedBy[called, default: []].append(taken)
							if rows[called].origin != rows[taken].origin {
								needed.insert(taken)
							}
						}
					}
				}
			}
		}
		var toVisit = Array(needed)
		while let called = toVisit.popLast() {
			for taken in handedBy[called] ?? [] {
				rowSteps += 1
				if needed.insert(taken).inserted {
					toVisit.append(taken)
				}
			}
		}
		for taken in candidates where !needed.contains(taken) {
			rows[taken].isUnneeded = true
		}
	}

	/// Declares each function of `functionsAtPlaces` at its place, with every function that calls it.
	///
	/// All calls of such a function hand on the member the place's function binds, so that function stands on every way from
	/// the root to it, and to whatever calls it. Where a function has two such places, one is inside the other, and it stands
	/// in the inner.
	private mutating func declareInside(_ functionsAtPlaces: [(function: Int, place: Place)], callers: [[Int]]) {
		// The function each one stands in, directly or further out, or itself: a way to the outermost found so far.
		var outermost = Array(functions.indices)
		// The walk reaches the outer function first, so the inner places come first here, and the last of one function's.
		for (function, place) in functionsAtPlaces.sorted(by: { ($0.place.function, $0.place.item, $0.function) > ($1.place.function, $1.place.item, $1.function) }) {
			var toVisit = [function]
			while var next = toVisit.popLast() {
				rowSteps += 1
				// What stands in an inner function already stands wherever that one does.
				while outermost[next] != next {
					rowSteps += 1
					outermost[next] = outermost[outermost[next]]
					next = outermost[next]
				}
				guard next != place.function else { continue }
				places[next] = place
				outermost[next] = place.function
				toVisit += callers[next]
			}
		}
	}

	/// Leaves `@Sendable` off each function of `functions` and off those between it and the function that binds the member it
	/// makes: that function’s plain builders call them, never a `@Sendable` closure, and what makes the member isn’t
	/// `@Sendable` either.
	private mutating func leaveSendableOff(_ functions: [(function: Int, binding: Int)], callers: [[Int]]) {
		// What binds the outer member comes first: the walk to it passes every function the walk to an inner one does.
		for (function, binding) in functions.sorted(by: { ($0.binding, $0.function) < ($1.binding, $1.function) }) {
			var toVisit = [function]
			while let next = toVisit.popLast() {
				rowSteps += 1
				guard next != binding, functionsNotSendable.insert(next).inserted else { continue }
				toVisit += callers[next]
			}
		}
	}

	/// Whether the function of index `index` is declared `@Sendable`.
	func isSendable(function index: Int) -> Bool {
		bodies[functions[index].body].isSendable && !functionsNotSendable.contains(index)
	}

	// MARK: Functions an actor takes a value from

	/// The `@Sendable` function of the same body as a plain one.
	struct SendableCopy {
		let sendable: Int
		/// The plain functions that call the plain one, among those that may be declared once.
		var callers = [Int]()
	}

	/// The plain functions that build an `actor`, or that make what an `actor`’s initializer takes, and those they call, each
	/// with its `@Sendable` copy, where the root declares both (`RootCode.declareFunctionsForActorsOnce()`).
	private(set) var functionsForActors = [Int: SendableCopy]()

	/// Finds `functionsForActors`, and has each take from its callers what its copy takes, so that both functions have the same
	/// text: a value of the root’s that the plain one would capture, and `nil` for a value that only the calls of the copy have.
	///
	/// Which bodies those are and whether they read alike is the module’s (`TypeBodies.copiesForActors`). What each root adds is the
	/// form in which its calls hand over each value. So a root looks at each call of those functions that it writes and twice at each
	/// of their rows.
	mutating func findFunctionsForActors(in module: TypeBodies) {
		let stepsBefore = rowSteps
		var toVisit = [(plain: Int, caller: Int?)]()
		// What a function that the module’s mocks share calls is written with that function.
		for (index, function) in functions.enumerated() where function.sharedName == nil {
			let body = bodies[function.body]
			guard body.buildsForActor else { continue }
			toVisit.append((index, nil))
			toVisit += body.calls.lazy.filter { !$0.isInPlace }.map { (self.function(ofBody: $0.body), nil) }
		}
		var callersOfOthers = [Int]()
		while let (plain, caller) = toVisit.popLast() {
			rowSteps += 1
			if functionsForActors[plain] == nil {
				guard let sendable = sendableCopy(ofFunction: plain, in: module) else {
					if let caller, !isSendable(function: plain) {
						callersOfOthers.append(caller)
					}
					continue
				}
				functionsForActors[plain] = SendableCopy(sendable: sendable)
				toVisit += bodies[functions[plain].body].calls.lazy.filter { !$0.isInPlace }.map { (function(ofBody: $0.body), plain) }
			}
			if let caller {
				functionsForActors[plain]?.callers.append(caller)
			}
		}
		// A function that calls one with no such copy, or with rows that differ, has other rows than its copy too.
		var takesOtherRows = Set<Int>()
		var toLeaveOut = callersOfOthers + functionsForActors.filter { module.copiesForActors[functions[$0.key].body]?.readsAlike != true || !canTakeRows(ofFunction: $0.value.sendable, in: $0.key) }.map(\.key)
		while let plain = toLeaveOut.popLast() {
			guard takesOtherRows.insert(plain).inserted else { continue }
			toLeaveOut += functionsForActors[plain]?.callers ?? []
		}
		for (plain, copy) in functionsForActors where !takesOtherRows.contains(plain) {
			for row in bodies[functions[plain].body].rows.indices {
				rowSteps += 1
				let (taken, copied) = (functions[plain].firstRow + row, functions[copy.sendable].firstRow + row)
				rows[taken].form = rows[copied].form
				rows[taken].capturedValue = rows[copied].capturedValue
				rows[taken].itemStoodInFor = rows[copied].itemStoodInFor
			}
		}
		GenerationWork.record(rowSteps - stepsBefore, by: step)
	}

	/// The `@Sendable` function of the same body as the plain function `function`, where the root declares both among its
	/// own, or the module’s file scope declares both. Those differ in their names, so a level that calls one is written
	/// with one name for both.
	private func sendableCopy(ofFunction function: Int, in module: TypeBodies) -> Int? {
		guard functions[function].sharedName == nil, places[function] == nil, !readsWhereBound(function),
		      let copy = module.copiesForActors[functions[function].body], reaches(body: Int32(copy.body))
		else { return nil }
		let sendable = self.function(ofBody: Int32(copy.body))
		return places[sendable] == nil && !readsWhereBound(sendable) && isSendable(function: sendable) ? sendable : nil
	}

	/// Whether `function` captures a value where a type binds it, and is declared there (`ValuesReadWhereBound`).
	func readsWhereBound(_ function: Int) -> Bool {
		valuesReadWhereBound?.functions.contains(function) == true
	}

	/// Whether each call of the plain function `plain` can hand over what the function `sendable` of the same body takes: the
	/// value the call has, as it is, or `nil` where the call has none and the parameter is optional.
	///
	/// A call that has the value in another form than a `LazilyInstantiated` parameter makes a wrapper in its argument, one for each
	/// call, where the function’s `actor`s need one each. `findWrappersMadeForEachReader()` has answered that for the rows as they
	/// stand, so a function takes no such parameter in another form than its own.
	private mutating func canTakeRows(ofFunction sendable: Int, in plain: Int) -> Bool {
		bodies[functions[plain].body].rows.indices.allSatisfy { index in
			rowSteps += 1
			let (row, copy) = (rows[functions[plain].firstRow + index], rows[functions[sendable].firstRow + index])
			guard row.madeMember == nil, copy.madeMember == nil, !row.takesMaker, !copy.takesMaker, row.isWrapperReturnedByClosure == copy.isWrapperReturnedByClosure, row.holdsSharedLazyValue == copy.holdsSharedLazyValue else { return false }
			guard copy.exists, copy.capturedValue == nil else { return row.exists == copy.exists && row.capturedValue == copy.capturedValue }
			guard !copy.isPlainWrapperTaken || row.form == copy.form && row.capturedValue == nil else { return false }
			guard row.exists else { return copy.form.contains(.mayBeNil) }
			return row.form.union(copy.form) == copy.form && row.form.union(.mayBeNil) == copy.form.union(.mayBeNil)
				&& (row.isCapturedAsSendable == copy.isCapturedAsSendable || !copy.form.contains(.isNotSendableWrapper))
		}
	}

	/// The item with which `body` binds the root's value `property` under the name the root binds it under, read through its
	/// row `row`: a type instantiates the value only if available, and nothing in the module builds it. A type declares a
	/// label once, so no other item of the body is of that name. An item that the mock may build itself
	/// (`TypeBody.Item.mayBeBuiltByMock`) is another value than the root's.
	private static func item(of body: TypeBody, bindingAgain property: Property, named name: String, readThroughRow row: Int) -> Int32? {
		body.reads(ofRow: row).lazy.map { body.reads[Int($0)].spot }.first { spot in
			guard body.items.indices.contains(Int(spot)), case .alias(_, _, isErased: false, _) = body.items[Int(spot)].kind, !body.items[Int(spot)].mayBeBuiltByMock else { return false }
			let bound = body.items[Int(spot)].property
			return bound.typeDescription == property.typeDescription && body.name(of: bound) == name
		}
	}
}
