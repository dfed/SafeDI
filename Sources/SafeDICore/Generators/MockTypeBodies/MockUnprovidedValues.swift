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
/// - no type beneath the mock evaluates a value in the function that builds it: one that nothing in the module builds and
///   this mock takes as a `@Sendable` closure, as where a `@Sendable` function of it builds the type that instantiates the
///   value, whatever other mocks take, or the default of an initializer’s parameter spelled `@autoclosure @Sendable`;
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
/// Made once per module, in one that has such a value: no mock looks at the types beneath it. The work grows with the
/// module’s bodies and their calls, with one more step for each of them per 64 mocks (`RootsHandingValues`).
struct MockUnprovidedValues: Sendable {
	init(of module: TypeBodies, closuresOfPlainValuesByRoot: [Int: Set<Property>], sendableConfigurationTypeNames: Set<String>) {
		// Only a `@Sendable` function, and a call that one makes again, is asked what it is handed.
		guard module.bodies.contains(where: { $0.isSendable && $0.declaresUnprovidedValue }) || module.bodies.contains(where: { $0.calls.contains(where: \.isRepeatedInSendableFunction) }) else { return }
		GenerationWork.record(module.bodies.reduce(module.bodies.count) { $0 + $1.calls.reduce($1.calls.count) { $0 + $1.answers.count } }, by: .findingHomesOfMockTypes)
		let callers = MockTypeHomes.callers(in: module)
		let buildsActor = MockTypeHomes.reaching(module.bodies.indices.filter { module.bodies[$0].sendsArgumentsToActor }, callers: callers)
		let buildsSendableField = MockTypeHomes.bodiesReadingSendableField(in: module, callers: callers, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		let bodiesReadingUnderAnotherName = Set(module.bodies.indices.lazy.filter { Self.readsUnderAnotherName(module.bodies[$0]) })
		let valuesAnsweredApart = RowsAnsweredApart(in: module, bodiesReadingUnderAnotherName: bodiesReadingUnderAnotherName)
		let roots = module.roots.filter { root in
			module.bodies[root].offersOverridesOfOnlyIfAvailable && !(buildsActor[root] && buildsSendableField[root]) && !valuesAnsweredApart.rootsReachingBothAnswers.contains(root)
		}
		guard !roots.isEmpty else { return }
		rootsHandingValues = RootsHandingValues(among: roots, in: module, callers: callers.map(Set.init), closuresOfPlainValuesByRoot: closuresOfPlainValuesByRoot, valuesAnsweredApart: valuesAnsweredApart).roots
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

	private var rootsHandingValues = Set<Int>()

	/// Whether the `@Sendable` functions of the mock whose root is the body `root` hand on such overrides.
	func areHanded(bySendableFunctionsOf root: Int) -> Bool {
		rootsHandingValues.contains(root)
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
	struct RowsAnsweredApart {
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
			for (position, row) in answeredApart.sorted().enumerated() {
				positionByRow[row] = position
			}
			GenerationWork.record(steps, by: .findingMockValuesAnsweredApart)
			findRowsReachedByDeclaration()
		}

		/// The roots that answer such a row themselves and build a type that answers it otherwise.
		private(set) var rootsReachingBothAnswers = Set<Int>()

		/// By body whose type reads a value only if available under another name: the roots beneath which a type hands it what
		/// that type declares and nothing provides.
		/// - Parameter reached: By body: the roots that build it, themselves or through the types they build.
		func rootsHandingDeclaredValue(reaching reached: [PositionSet], startingWith empty: PositionSet) -> [Int: PositionSet] {
			guard !rowsReadUnderAnotherNameByBody.isEmpty else { return [:] }
			var rootsByRow = [PositionSet](repeating: empty, count: rowsBeneath.count)
			for (body, rows) in answeredByDeclaration.enumerated() {
				for row in rows {
					rootsByRow[row].formUnion(reached[body])
				}
			}
			var rowsAbove = [Set<Int>](repeating: [], count: rowsBeneath.count)
			for (row, rows) in rowsBeneath.enumerated() {
				for beneath in rows {
					rowsAbove[beneath].insert(row)
				}
			}
			rootsByRow = PositionSet.unions(of: rootsByRow, reachedBy: rowsAbove, startingWith: empty)
			return rowsReadUnderAnotherNameByBody.mapValues { rows in rows.reduce(into: empty) { $0.formUnion(rootsByRow[$1]) } }
		}

		private mutating func findRowsReachedByDeclaration() {
			guard !positionByRow.isEmpty else { return }
			let empty = PositionSet(count: positionByRow.count)
			let readBeneathRow = PositionSet.unions(
				of: rowsBeneath.indices.map { row in PositionSet(count: positionByRow.count, containing: positionByRow[row]) },
				reachedBy: rowsBeneath,
				startingWith: empty,
			)
			func read(in rows: Set<Int>) -> PositionSet {
				GenerationWork.record((rows.count + 1) * empty.words.count, by: .findingMockValuesAnsweredApart)
				return rows.reduce(into: empty) { $0.formUnion(readBeneathRow[$1]) }
			}
			let reachedByDeclaration = PositionSet.unions(of: answeredByDeclaration.map(read(in:)), reachedBy: calledBodies, startingWith: empty)
			rootsReachingBothAnswers = Set(answeredByRoot.lazy.filter { root, rows in reachedByDeclaration[root].intersects(read(in: rows)) }.map(\.key))
		}

		private mutating func add(_ body: TypeBody, at index: Int, in module: TypeBodies) {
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
}
