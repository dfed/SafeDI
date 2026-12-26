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

/// Whether a mock gives a type that a `@Sendable` function builds the override `mock()` takes of a value that the type
/// declares and nothing in the module provides.
///
/// An app gives the type `nil` and captures nothing, so a mock that captured an override that isn’t `Sendable` would not
/// compile although nobody sets it. 2.4.6 hands the override over only in mocks simple enough for its node records, and
/// tests rely on it there. The conditions are those of its records:
///
/// - no type beneath the mock receives that override, only declarations ask for it (`TypeBodies.overridesReceived(fromRoot:)`);
/// - where the mock itself builds a loop of types, a function that isn’t `@Sendable` builds a type that declares such a
///   value, and each type built in a `@Sendable` function of its own is built as one property and each it builds itself by
///   one call, or it is its initializer alone and reads nothing;
/// - outside `@Sendable` functions, no type that reads the value from above only if available and is built as one property
///   gets the mocked type’s own in one place and a nearer declaration’s elsewhere (`RowsAnsweredApart`). For a type that
///   reads it under another name (`@Received(fulfilledByDependencyNamed:ofType:onlyIfAvailable:)`), as many properties too;
/// - no type that reads a value only if available under another name is built in a `@Sendable` function as one property and
///   there or elsewhere as another, nor by one type that stands outside such a function and beneath one, where a nearer
///   declaration answers the read. An app that builds the value gives it to the types of both places. The mock gives them
///   2.4.6’s `nil`: it would have to capture the override, and where the value isn’t `Sendable` it would not compile;
/// - a mocked type built again in a `@Sendable` function builds no type that builds another in a function, as a configured
///   or a wrapped one is;
/// - the mock doesn’t build an actor beside a type whose `Sendable` configuration holds a value for a parameter;
/// - each type built in a `@Sendable` function of its own is built by one call, and no type it builds is built in another;
/// - each type further beneath such a function is built by one call, and as one property where it declares such a value;
/// - no actor beneath such a function is sent a wrapper;
/// - a type that one call beneath such a function builds is written in place, or the mocked type builds the function’s own
///   type and each type between the two is built by one call as well; and
/// - a type that such a function builds itself and that declares one is built as one property; in a module of several
///   mocks also as several, where one call builds it, none is a `Sendable` wrapper, and no two are a lazy and a plain one of one label.
///
/// Made once per module. The work grows with the module’s bodies and their calls, in a module that has such a value.
struct MockUnprovidedValues: Sendable {
	init(of module: TypeBodies, sendableConfigurationTypeNames: Set<String>) {
		guard module.bodies.contains(where: \.declaresUnprovidedValue) else { return }
		GenerationWork.record(module.bodies.reduce(module.bodies.count) { $0 + $1.calls.reduce($1.calls.count) { $0 + $1.answers.count } }, by: .findingHomesOfMockTypes)
		let callers = MockTypeHomes.callers(in: module)
		let buildsActor = MockTypeHomes.reaching(module.bodies.indices.filter { module.bodies[$0].sendsArgumentsToActor }, callers: callers)
		let buildsSendableField = MockTypeHomes.bodiesReadingSendableField(in: module, callers: callers, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		rootsBuildingActorBesideField = Set(module.roots.filter { buildsActor[$0] && buildsSendableField[$0] })
		bodiesReadingUnderAnotherName = Set(module.bodies.indices.lazy.filter { Self.readsUnderAnotherName(module.bodies[$0]) })
		valuesAnsweredApart = RowsAnsweredApart(in: module, bodiesReadingUnderAnotherName: bodiesReadingUnderAnotherName)
	}

	/// Whether the type that `body` builds reads a value only if available under another name than the one it is declared as. A
	/// body that calls another module’s type reads under that type’s names.
	private static func readsUnderAnotherName(_ body: TypeBody) -> Bool {
		guard case .type = body.kind else { return false }
		return body.scope.instantiable.dependencies.contains { dependency in
			if case .aliased(_, _, onlyIfAvailable: true) = dependency.source {
				true
			} else {
				false
			}
		}
	}

	private var rootsBuildingActorBesideField = Set<Int>()
	private var valuesAnsweredApart: RowsAnsweredApart?
	private var bodiesReadingUnderAnotherName = Set<Int>()

	/// Where a mock builds a type that reads a value only if available under another name.
	private struct RenamingReader {
		struct Place: Hashable {
			let owner: ObjectIdentifier
			let property: Property
		}

		var properties = Set<Property>()
		var placesOutsideSendableFunctions = Set<Place>()
		/// The places in `@Sendable` functions, each with the body of the type that builds the reader there.
		var placesInSendableFunctions = [(place: Place, body: Int, isHandedDeclaredValue: Bool)]()

		/// Whether the mock gives the types of its `@Sendable` functions `nil` for the reader.
		/// - Parameter bodies: The bodies that a `@Sendable` function builds other than in a `Sendable` wrapper.
		func isGivenNil(inPlaceBySendableFunctions bodies: Set<Int>) -> Bool {
			!placesInSendableFunctions.isEmpty && properties.count > 1
				|| placesInSendableFunctions.contains { place, body, isHandedDeclaredValue in
					isHandedDeclaredValue && bodies.contains(body) && placesOutsideSendableFunctions.contains(place)
				}
		}
	}

	/// A type, built as one property.
	private struct Built: Hashable {
		let record: ObjectIdentifier
		let property: Property
	}

	/// What a type is built as: at most two elements for each property.
	private struct FormsBuilt {
		private(set) var propertyCount = 0
		private(set) var isBuiltInSendableWrapper = false
		private(set) var lazyLabels = Set<String>()
		private(set) var constantLabels = Set<String>()

		/// Adds a property the type isn't yet counted as.
		mutating func add(_ property: Property) {
			propertyCount += 1
			isBuiltInSendableWrapper = isBuiltInSendableWrapper || property.propertyType.isSendable
			if property.propertyType.isLazilyInstantiated {
				lazyLabels.insert(property.label)
			}
			if property.propertyType.isConstant {
				constantLabels.insert(property.label)
			}
		}
	}

	/// The rows of the module’s bodies that a type reads only if available, itself or through the types that hand them on, and
	/// that some mocked type answers itself, and a type beneath some mocked type with what it declares and nothing provides.
	/// What a type in between makes or is forwarded isn’t an answer that counts, nor is one given to a type that a `@Sendable`
	/// function builds: 2.4.6 writes such a type again in each of them, so none is asked for both answers. Nor is one that is
	/// built as two properties, since 2.4.6 writes a function for each. For a type that reads the value under another name,
	/// both are answers that count.
	///
	/// Which mocks reach both answers of one row is found with no walk per mock: what a body reaches is what it answers
	/// itself and what the bodies it calls reach, and a loop of bodies reaches one set. A function that the mocks share
	/// answers as one that each writes.
	///
	/// Made once per module. The work grows with the module’s bodies, their reads and what their calls hand. A module that has
	/// such rows takes for each body, row and row of a built property, and for each call and row handed on, one more step per
	/// 64 of them.
	private struct RowsAnsweredApart {
		/// - Parameter bodiesReadingUnderAnotherName: The bodies whose type reads a value only if available under another name.
		init(in module: TypeBodies, bodiesReadingUnderAnotherName: Set<Int>) {
			self.bodiesReadingUnderAnotherName = bodiesReadingUnderAnotherName
			var rowCount = 0
			for body in module.bodies {
				firstRowByBody.append(rowCount)
				rowCount += body.rows.count
			}
			rowsBeneath = [Set<Int>](repeating: [], count: rowCount)
			answeredByDeclaration = [Set<Int>](repeating: [], count: module.bodies.count)
			calledBodies = module.bodies.map { Set($0.calls.map { Int($0.body) }) }
			var steps = module.bodies.count
			for (index, body) in module.bodies.enumerated() {
				steps += body.reads.count + body.calls.reduce(0) { $0 + $1.answers.count }
				add(body, at: index, in: module)
			}
			steps += rowsBeneath.count
			let handedByDeclaration = rowsHanded(answeredByDeclaration)
			let answeredApart = handedByDeclaration.intersection(rowsHanded(Array(answeredByRoot.values))).filter { row in
				row < rowCount ? readUnderAnotherName.contains(row) : !rowsBeneath[row].isDisjoint(with: readUnderSameName)
			}
			for (position, row) in answeredApart.union(handedByDeclaration.intersection(readUnderAnotherName)).sorted().enumerated() {
				positionByRow[row] = position
			}
			GenerationWork.record(steps, by: .findingMockValuesAnsweredApart)
			findRowsReachedByDeclaration()
		}

		/// The roots that answer such a row themselves and build a type that answers it otherwise.
		private(set) var rootsReachingBothAnswers = Set<Int>()

		/// Whether a type beneath `root` hands the type that `body` builds what it declares and nothing provides.
		func isHandedDeclaredValue(_ body: Int, beneath root: Int) -> Bool {
			guard let rows = rowsReachedByDeclarationByRoot[root] else { return false }
			return rowsReadUnderAnotherNameByBody[body, default: []].contains { positionByRow[$0].map(rows.contains) == true }
		}

		private mutating func findRowsReachedByDeclaration() {
			guard !positionByRow.isEmpty else { return }
			let empty = RowSet(count: positionByRow.count)
			let readBeneathRow = Self.union(
				of: rowsBeneath.indices.map { row in RowSet(count: positionByRow.count, containing: positionByRow[row]) },
				reachedBy: rowsBeneath,
				startingWith: empty,
			)
			func read(in rows: Set<Int>) -> RowSet {
				GenerationWork.record((rows.count + 1) * empty.words.count, by: .findingMockValuesAnsweredApart)
				return rows.reduce(into: empty) { $0.formUnion(readBeneathRow[$1]) }
			}
			let reachedByDeclaration = Self.union(of: answeredByDeclaration.map(read(in:)), reachedBy: calledBodies, startingWith: empty)
			rootsReachingBothAnswers = Set(answeredByRoot.lazy.filter { root, rows in reachedByDeclaration[root].intersects(read(in: rows)) }.map(\.key))
			rowsReachedByDeclarationByRoot = Dictionary(roots.map { ($0, reachedByDeclaration[$0]) }, uniquingKeysWith: { first, _ in first })
		}

		/// Some of the rows answered apart, a bit for each.
		private struct RowSet {
			init(count: Int, containing position: Int? = nil) {
				words = [UInt64](repeating: 0, count: (count + 63) / 64)
				if let position {
					words[position / 64] = 1 << UInt64(position % 64)
				}
			}

			private(set) var words: [UInt64]

			mutating func formUnion(_ other: RowSet) {
				for index in words.indices {
					words[index] |= other.words[index]
				}
			}

			func contains(_ position: Int) -> Bool {
				words[position / 64] & (1 << UInt64(position % 64)) != 0
			}

			func intersects(_ other: RowSet) -> Bool {
				zip(words, other.words).contains { $0 & $1 != 0 }
			}
		}

		/// By node: the union of its own set in `sets` and those of every node that `arrows` lead to from it.
		private static func union(of sets: [RowSet], reachedBy arrows: [Set<Int>], startingWith empty: RowSet) -> [RowSet] {
			GenerationWork.record(arrows.reduce(arrows.count) { $0 + $1.count } * empty.words.count, by: .findingMockValuesAnsweredApart)
			let componentByNode = ScopeGenerator.stronglyConnectedComponents(of: arrows)
			// Tarjan’s algorithm finishes a component after every component it reaches.
			var sets = sets
			var nodesByComponent = [Int: [Int]]()
			for (node, component) in componentByNode.enumerated() {
				nodesByComponent[component, default: []].append(node)
			}
			for component in 0..<nodesByComponent.count {
				let nodes = nodesByComponent[component, default: []]
				var union = empty
				for node in nodes {
					union.formUnion(sets[node])
					for target in arrows[node] where componentByNode[target] != component {
						union.formUnion(sets[target])
					}
				}
				for node in nodes {
					sets[node] = union
				}
			}
			return sets
		}

		private mutating func add(_ body: TypeBody, at index: Int, in module: TypeBodies) {
			if body.isRoot {
				roots.append(index)
			}
			for read in body.reads where !read.isRequired && !read.isUnprovided {
				if case let .row(row) = read.answer {
					if bodiesReadingUnderAnotherName.contains(index) {
						readUnderAnotherName.insert(firstRowByBody[index] + Int(row))
						rowsReadUnderAnotherNameByBody[index, default: []].append(firstRowByBody[index] + Int(row))
					} else {
						readUnderSameName.insert(firstRowByBody[index] + Int(row))
					}
				}
			}
			for call in body.calls where !bodiesReadingUnderAnotherName.isEmpty || !module.bodies[Int(call.body)].isSendable {
				// The rows of a body that a `@Sendable` function calls stand for no property, so only a reader under another name counts there.
				let firstRow = module.bodies[Int(call.body)].isSendable
					? firstRowByBody[Int(call.body)]
					: firstRow(of: BuiltBody(body: call.body, property: body.items[Int(call.spot)].property), in: module)
				for (row, answer) in call.answers.enumerated() where !module.isUnprovided(module.bodies[Int(call.body)].rows[row]) {
					let called = firstRow + row
					switch answer {
					case let .row(above) where !module.isUnprovided(body.rows[Int(above)]):
						rowsBeneath[firstRowByBody[index] + Int(above)].insert(called)
					case .row:
						answeredByDeclaration[index].insert(called)
					case let .item(item) where !body.isRoot && TypeBodies.isUnprovided(body.items[Int(item)]):
						answeredByDeclaration[index].insert(called)
					case .field, .forwarded, .handed, .item, .level, .made, .nothing, .notBoundYet:
						if body.isRoot {
							answeredByRoot[index, default: []].insert(called)
						}
					}
				}
			}
		}

		/// The index of the first row of `built`, each of whose rows leads to the body’s own.
		private mutating func firstRow(of built: BuiltBody, in module: TypeBodies) -> Int {
			if let firstRow = firstRowByBuiltBody[built] {
				return firstRow
			} else {
				let firstRow = rowsBeneath.count
				let firstRowOfBody = firstRowByBody[Int(built.body)]
				rowsBeneath += module.bodies[Int(built.body)].rows.indices.map { [firstRowOfBody + $0] }
				firstRowByBuiltBody[built] = firstRow
				return firstRow
			}
		}

		/// The rows in `rowsByBody` and every row that their bodies hand them on as.
		private func rowsHanded(_ rowsByBody: [Set<Int>]) -> Set<Int> {
			var visited = rowsByBody.reduce(into: Set()) { $0.formUnion($1) }
			var pending = Array(visited)
			while let row = pending.popLast() {
				pending += rowsBeneath[row].filter { visited.insert($0).inserted }
			}
			return visited
		}

		/// A body, called for one property.
		private struct BuiltBody: Hashable {
			let body: Int32
			let property: Property
		}

		private let bodiesReadingUnderAnotherName: Set<Int>
		private var rowsReadUnderAnotherNameByBody = [Int: [Int]]()
		private var roots = [Int]()
		private var rowsReachedByDeclarationByRoot = [Int: RowSet]()
		/// By body: the index of its first row among those of all bodies, which those of the bodies called for a property follow.
		private var firstRowByBody = [Int]()
		private var firstRowByBuiltBody = [BuiltBody: Int]()
		private var readUnderSameName = Set<Int>()
		private var readUnderAnotherName = Set<Int>()
		/// By body: the rows that its calls answer with what a type declares and nothing provides.
		private var answeredByDeclaration: [Set<Int>]
		/// By root: the rows that its calls answer.
		private var answeredByRoot = [Int: Set<Int>]()
		/// By row: the rows its body hands it on as, each as one of the property that is built, which leads to the called body’s.
		private var rowsBeneath: [Set<Int>]
		private let calledBodies: [Set<Int>]
		private var positionByRow = [Int: Int]()
	}

	/// The work grows with the functions the root writes and their calls, as `RootReads` does, in a mock that takes an
	/// override of what is received only if available. Where a `@Sendable` function that the root writes builds a type that
	/// declares such a value, the types beneath the functions it calls and their calls count as well: one of them can build
	/// a type that the root’s own functions build too, and only then do several calls build it. Only there does the work grow
	/// with every type and call beneath the root.
	/// - Parameter isShared: Whether the root calls a function for the body that it doesn’t write. Neither that body nor one
	///   beneath it declares such a value (`MockTypeHomes`).
	func areHanded(bySendableFunctionsOf root: Int, in module: TypeBodies, isShared: (_ body: Int) -> Bool) -> Bool {
		guard module.bodies[root].offersOverridesOfOnlyIfAvailable, !rootsBuildingActorBesideField.contains(root), valuesAnsweredApart?.rootsReachingBothAnswers.contains(root) != true else { return false }
		func built(by call: TypeBody.Call, of body: Int) -> Built {
			Built(record: ObjectIdentifier(module.bodies[Int(call.body)].scope.identity), property: module.bodies[body].items[Int(call.spot)].property)
		}
		/// Whether what `call`, of a body beneath a `@Sendable` function, builds is in a function of its own there.
		func isBuiltInAnother(_ built: Built, by body: Int) -> Bool {
			built.property.propertyType.isSendable || module.bodies[body].sendsArgumentsToActor && !built.property.propertyType.isConstant
		}
		let rootRecord = ObjectIdentifier(module.bodies[root].scope.identity)
		var visitedBodies: Set = [root]
		var formsByRecord = [ObjectIdentifier: FormsBuilt]()
		var callersByBuilt = [Built: Set<ObjectIdentifier>]()
		var renamingReadersByRecord = [ObjectIdentifier: RenamingReader]()
		var bodiesBuiltInPlaceBySendableFunctions = Set<Int>()
		var builtInSendableFunctions = [(built: Built, body: Int)]()
		var buildsLoop = false
		var callCount = 0
		func walk(from start: [Int], entering isEntered: (_ body: Int) -> Bool) {
			var pending = start
			while let body = pending.popLast() {
				buildsLoop = buildsLoop || module.bodies[body].isInLoopOfCalls
				callCount += module.bodies[body].calls.count
				for call in module.bodies[body].calls {
					let built = built(by: call, of: body)
					if callersByBuilt[built] == nil {
						formsByRecord[built.record, default: FormsBuilt()].add(built.property)
						if built.property.propertyType.isSendable {
							builtInSendableFunctions.append((built, Int(call.body)))
						}
					}
					callersByBuilt[built, default: []].insert(ObjectIdentifier(module.bodies[body].scope.identity))
					if bodiesReadingUnderAnotherName.contains(Int(call.body)) {
						let place = RenamingReader.Place(owner: ObjectIdentifier(module.bodies[body].scope.identity), property: built.property)
						renamingReadersByRecord[built.record, default: RenamingReader()].properties.insert(built.property)
						if module.bodies[body].isSendable {
							renamingReadersByRecord[built.record]?.placesInSendableFunctions.append((place, body, valuesAnsweredApart?.isHandedDeclaredValue(Int(call.body), beneath: root) == true))
						} else {
							renamingReadersByRecord[built.record]?.placesOutsideSendableFunctions.insert(place)
						}
					}
					if module.bodies[body].isSendable, !built.property.propertyType.isSendable {
						bodiesBuiltInPlaceBySendableFunctions.insert(Int(call.body))
					}
					if isEntered(Int(call.body)), visitedBodies.insert(Int(call.body)).inserted {
						pending.append(Int(call.body))
					}
				}
			}
		}
		var sharedBodies = [Int]()
		walk(from: [root]) { body in
			guard isShared(body) else { return true }
			sharedBodies.append(body)
			return false
		}
		let isAskedOfSharedFunctions = visitedBodies.contains { module.bodies[$0].isSendable && module.bodies[$0].declaresUnprovidedValue }
		if isAskedOfSharedFunctions {
			walk(from: sharedBodies.filter { visitedBodies.insert($0).inserted }) { _ in true }
		}
		GenerationWork.record(visitedBodies.count + callCount, by: .settlingReadsOfMock)
		// Only a `@Sendable` function is asked what it is handed.
		guard !builtInSendableFunctions.isEmpty, !buildsLoop || visitedBodies.contains(where: { !module.bodies[$0].isSendable && module.bodies[$0].declaresUnprovidedValue }), !renamingReadersByRecord.values.contains(where: { $0.isGivenNil(inPlaceBySendableFunctions: bodiesBuiltInPlaceBySendableFunctions) }) else { return false }
		/// How many properties the type is built as, the mock itself being one.
		func propertyCount(_ record: ObjectIdentifier) -> Int {
			(formsByRecord[record]?.propertyCount ?? 0) + (record == rootRecord ? 1 : 0)
		}
		/// The type that builds `built`, where one call does.
		func onlyCaller(of built: Built) -> ObjectIdentifier? {
			let callers = callersByBuilt[built, default: []]
			guard callers.count == 1, let caller = callers.first, propertyCount(caller) == 1 else { return nil }
			return caller
		}
		/// Whether the type is built in a `Sendable` wrapper, or lazily and plainly as properties of `property`’s label.
		func isBuiltInConflictingForms(_ record: ObjectIdentifier, as property: Property) -> Bool {
			guard let forms = formsByRecord[record] else { return false }
			return forms.isBuiltInSendableWrapper || forms.lazyLabels.contains(property.label) && forms.constantLabels.contains(property.label)
		}
		let mockedType = module.bodies[root].scope.instantiable.concreteInstantiable
		var walkedRecords = Set<ObjectIdentifier>()
		for (sendable, body) in builtInSendableFunctions {
			let calls = module.bodies[body].calls
			guard module.bodies[body].scope.instantiable.concreteInstantiable != mockedType || !Set(calls.map(\.body)).contains(where: { buildsInFunction($0, in: module) }) else { return false }
			// The mocked type’s own record is on a loop of calls, which its records lay out.
			guard sendable.record != rootRecord else { continue }
			if buildsLoop {
				// The initializer alone, which reads nothing.
				guard !calls.isEmpty || module.bodies[body].declaresUnprovidedValue else { continue }
				guard propertyCount(sendable.record) == 1 else { return false }
			}
			guard let builder = onlyCaller(of: sendable) else { return false }
			for call in calls {
				let child = built(by: call, of: body)
				guard !isBuiltInAnother(child, by: body) else { return false }
				let hasOneCall = onlyCaller(of: child) != nil
				let isBuiltFromMockedType = builder == rootRecord
				guard hasOneCall || !buildsLoop, !hasOneCall || isBuiltFromMockedType || isWrittenInPlace(call.body, as: child.property, in: module) else { return false }
				if module.bodies[Int(call.body)].declaresUnprovidedValue, propertyCount(child.record) > 1 {
					guard hasOneCall, module.roots.count > 1, !isBuiltInConflictingForms(child.record, as: child.property) else { return false }
				}
				var beneath = walkedRecords.insert(child.record).inserted ? [Int(call.body)] : []
				while let parent = beneath.popLast() {
					for call in module.bodies[parent].calls {
						let descendant = built(by: call, of: parent)
						guard onlyCaller(of: descendant) != nil, !isBuiltInAnother(descendant, by: parent), propertyCount(descendant.record) == 1 || !module.bodies[Int(call.body)].declaresUnprovidedValue, hasOneCall && isBuiltFromMockedType || isWrittenInPlace(call.body, as: descendant.property, in: module) else { return false }
						beneath.append(Int(call.body))
					}
				}
			}
		}
		return true
	}

	/// Whether a call of the body at the index `body` is the type’s initializer alone, without a function around it.
	private func isWrittenInPlace(_ body: Int32, as property: Property, in module: TypeBodies) -> Bool {
		let body = module.bodies[Int(body)]
		return property.propertyType.isConstant && body.calls.isEmpty && !body.declaresUnprovidedValue && !body.mockConstruction.hasConfiguration
	}

	/// Whether the type of the body at the index `body` builds one in a function: a type with a configuration, or in a wrapper.
	private func buildsInFunction(_ body: Int32, in module: TypeBodies) -> Bool {
		let body = module.bodies[Int(body)]
		return body.calls.contains { module.bodies[Int($0.body)].mockConstruction.hasConfiguration || !body.items[Int($0.spot)].property.propertyType.isConstant }
	}
}
