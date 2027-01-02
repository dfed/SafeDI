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

/// Which reads only if available of a mock’s tree get `nil`, because every app that holds the tree gives them `nil` too.
extension TypeBodies {
	/// The bodies that hold a row that what else a tree declares or requires may leave `nil` (`isPinnable(_:)`). Most mocks hold
	/// none, so nothing more is asked of their calls.
	func bodiesWithPinnableRows() -> Set<Int> {
		GenerationWork.record(bodies.reduce(0) { $0 + $1.rows.count }, by: .answeringReadsFromAbove)
		return Set(bodies.indices.filter { bodies[$0].rows.contains(where: isPinnable) })
	}

	/// The calls’ answers that a declaration of the calling type hides in every form (`isHidden(_:byDeclarations:)`).
	func answersHiddenByDeclarations(bodiesWithPinnableRows: Set<Int>) -> [(body: Int, call: Int, row: Int)] {
		guard !bodiesWithPinnableRows.isEmpty else { return [] }
		var answers = [(body: Int, call: Int, row: Int)]()
		for (index, body) in bodies.enumerated() {
			let dependencies = body.scope.instantiable.dependencies
			guard !body.calls.isEmpty else { continue }
			let declaredByType = [String: [Property]](grouping: dependencies.lazy.filter { !$0.source.isReceived }.map(\.property), by: \.label)
			guard !declaredByType.isEmpty else { continue }
			for (call, called) in body.calls.enumerated() where bodiesWithPinnableRows.contains(Int(called.body)) && body.isInstantiatedByType(atSpot: called.spot) {
				let rows = bodies[Int(called.body)].rows
				GenerationWork.record(called.answers.count, by: .findingReadsPinnedInMocks)
				for (row, answer) in called.answers.enumerated() where isPinnable(rows[row]) && body.origin(of: answer)?.isNearerThanReadsOfType != true {
					if Self.isHidden(values[Int(rows[row].value)], byDeclarations: declaredByType) {
						answers.append((index, call, row))
					}
				}
			}
		}
		return answers
	}

	/// Whether `row` is read only if available from a declaration above, so that what else its tree requires of the label may
	/// leave it `nil`. Another module’s public mock that builds the value where it is handed `nil` takes it for a type that requires it.
	private func isPinnable(_ row: TypeBody.Row) -> Bool {
		let value = values[Int(row.value)]
		return !row.isRequired && row.readers.isDisjoint(with: [.declaring, .builtByCalledMock]) && !value.passesUnprovided && !value.isGivenOnlyByOverride
	}

	/// What the tree of the mocked type requires from above it, by label.
	private func neededByTree(ofRoot body: TypeBody) -> [String: [TypeBody.ReadValue]] {
		var needed = neededFromAbove(by: body)
		for called in body.calls where body.isInstantiatedByType(atSpot: called.spot) {
			add(neededBy: called, of: body, to: &needed)
		}
		return needed
	}

	/// Adds what the tree of `called`, a call of `body`, requires from above `body`. An app builds a dependency that the type of
	/// `body` receives above that type, so the tree of such a one requires also what the mock hands it of the type’s own values.
	private func add(neededBy called: TypeBody.Call, of body: TypeBody, to needed: inout [String: [TypeBody.ReadValue]]) {
		let rows = bodies[Int(called.body)].rows
		GenerationWork.record(called.answers.count, by: .findingReadsPinnedInMocks)
		let isReceived = !body.isInstantiatedByType(atSpot: called.spot)
		for (row, answer) in called.answers.enumerated() where (rows[row].isRequired || rows[row].readers.contains(.requiredByTypeOfCalledMock)) && rows[row].readers.contains(.receiving) && (isReceived || body.origin(of: answer)?.isNearerThanReadsOfType != true) {
			let value = values[Int(rows[row].value)]
			// Few forms of one label stand side by side, however many types of the tree require it.
			if !needed[value.property.label, default: []].contains(value) {
				needed[value.property.label, default: []].append(value)
			}
		}
	}

	/// The answers of the mocks’ roots to reads only if available that get `nil` because of what else stands beneath the one
	/// place above the tree that could declare the label: another type of the tree requires the label in a form that no
	/// declaration gives both, or the mocked type is a root, above which nothing stands. The mocked type’s own tree and the
	/// tree of each dependency it receives are judged apart, since an app builds them in different places.
	func answersPinnedInTreesOfMocks(bodiesWithPinnableRows: Set<Int>) -> [(body: Int, call: Int, row: Int)] {
		var answers = [(body: Int, call: Int, row: Int)]()
		for root in roots {
			let body = bodies[root]
			let calls = body.calls.enumerated().filter { bodiesWithPinnableRows.contains(Int($0.element.body)) }
			guard !calls.isEmpty else { continue }
			let neededByOwnTree = neededByTree(ofRoot: body)
			for (call, called) in calls {
				let isInOwnTree = body.isInstantiatedByType(atSpot: called.spot)
				var needed = neededByOwnTree
				if !isInOwnTree {
					needed = [:]
					add(neededBy: called, of: body, to: &needed)
				}
				let rows = bodies[Int(called.body)].rows
				GenerationWork.record(called.answers.count, by: .findingReadsPinnedInMocks)
				for (row, answer) in called.answers.enumerated() where isPinnable(rows[row]) && answer != .nothing && (!isInOwnTree || body.origin(of: answer)?.isNearerThanReadsOfType != true) {
					if body.scope.instantiable.isRoot || Self.isHidden(values[Int(rows[row].value)], by: needed) {
						answers.append((root, call, row))
					}
				}
			}
		}
		return answers
	}

	/// The reads only if available of the mocked types themselves that their trees leave `nil` so.
	func readsPinnedInTreesOfMocks() -> [(root: Int, read: Int)] {
		var reads = [(root: Int, read: Int)]()
		for root in roots {
			let body = bodies[root]
			let dependenciesOnlyIfAvailable = Set(body.scope.instantiable.dependencies.enumerated().lazy.filter { $0.element.source == .received(onlyIfAvailable: true) }.map { Int32($0.offset) })
			guard !dependenciesOnlyIfAvailable.isEmpty else { continue }
			GenerationWork.record(body.reads.count, by: .findingReadsPinnedInMocks)
			let readsOnlyIfAvailable = body.reads.indices.filter { index in
				let read = body.reads[index]
				return dependenciesOnlyIfAvailable.contains(read.dependency) && !read.isRequired && !read.isUnprovided && read.answer != .nothing
			}
			guard !readsOnlyIfAvailable.isEmpty else { continue }
			let needed = neededByTree(ofRoot: body)
			for index in readsOnlyIfAvailable where body.scope.instantiable.isRoot || Self.isHidden(values[Int(body.reads[index].value)], by: needed) {
				reads.append((root, index))
			}
		}
		return reads
	}

	/// Notes on each mock’s root, for the comment at what `mock()` offers, who gets `nil` in place of it: the mocked type by
	/// `reads`, and what it builds by `answers`.
	mutating func noteReadersPassedNil(byAnswers answers: [(body: Int, call: Int, row: Int)], andReads reads: [(root: Int, read: Int)]) {
		for (root, read) in reads {
			if case let .forwarded(position) = bodies[root].reads[read].answer {
				bodies[root].note(bodies[root].scope.instantiable.concreteInstantiable.asSource, isPassedNilForValueAt: Int(position))
			}
		}
		for (root, call, row) in answers {
			if case let .forwarded(position) = bodies[root].calls[call].answers[row] {
				bodies[root].note(bodies[root].items[Int(bodies[root].calls[call].spot)].property.label, isPassedNilForValueAt: Int(position))
			}
		}
	}
}
