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

/// Names a mock's tree binds, which a name `mock()` gives is told apart from: names listed for this mock, and names read
/// from the rows the module's mocks share, asked of the rows and never listed.
///
/// A mock lists the names beneath it nowhere, since mocks that build one type share the names beneath that type: listing
/// them would grow with the mocks times the names. A question asks the rows of the mock's own children, and of the fills of
/// the calls the mock takes builders for. Where a mock has many of either and asks for more than one name, their rows are
/// joined first (`joined(forQuestions:)`), a word for each 64 names, as the fold joins them for the type itself: a mock asks
/// for a name per builder, so asking each child for each name would take the square of what the mock builds.
struct NamesBoundInMockTree: Sendable {
	/// The names each state of a module's facts binds, and the states beneath it.
	struct Table: Sendable {
		/// - Parameter ownNames: The names each state binds itself, as positions in `names`.
		init(names: [String], ownNames: [[Int32]], states: MockParameterStates) {
			var columnByName = [String: Int32](minimumCapacity: names.count)
			for (column, name) in names.enumerated() {
				columnByName[name] = Int32(column)
			}
			self.names = names
			self.columnByName = columnByName
			rows = states.folded(columnCount: names.count, ownNames)
		}

		/// The names the trees of `states` bind.
		func names(beneath states: [Int32]) -> NamesBoundInMockTree {
			var bound = NamesBoundInMockTree()
			let states = states.filter { !rows.isEmpty(of: $0) }
			if !states.isEmpty {
				bound.beneath.append((self, .rows(states)))
			}
			return bound
		}

		fileprivate let names: [String]
		fileprivate let columnByName: [String: Int32]
		fileprivate let rows: MockParameterStates.Rows
	}

	init(_ names: some Sequence<String> = []) {
		listed = Set(names)
	}

	func contains(_ name: String) -> Bool {
		if listed.contains(name) {
			true
		} else {
			beneath.contains { table, names in
				guard let column = table.columnByName[name] else { return false }
				switch names {
				case let .rows(states):
					GenerationWork.record(states.count, by: .workingOutMockParameters)
					return states.contains { table.rows.contains(column, of: $0) }
				case let .joined(words):
					// One look-up, as of a name listed, which counts as no step: joining the rows counted what they hold.
					let (word, bit) = column.quotientAndRemainder(dividingBy: 64)
					return words[word, default: 0] & 1 << UInt64(bit) != 0
				}
			}
		}
	}

	/// Whether no name of `names` is bound.
	func isDisjoint(with names: Set<String>) -> Bool {
		let bound = joined(forQuestions: names.count)
		return !names.contains(where: bound.contains)
	}

	/// The same names, for a caller that asks for `questionCount` of them: the rows of many states are joined where that
	/// takes fewer steps than asking each row for each name. Most mocks ask for none, and join nothing.
	func joined(forQuestions questionCount: Int) -> NamesBoundInMockTree {
		guard questionCount > 1 else { return self }
		var joined = self
		for index in beneath.indices {
			guard case let .rows(states) = beneath[index].names, states.count > SharedNames.maximumStatesAskedForEachName else { continue }
			joined.beneath[index].names = .joined(beneath[index].table.rows.joinedCountedForMockParameters(of: states))
		}
		return joined
	}

	mutating func insert(_ name: String) {
		listed.insert(name)
	}

	mutating func formUnion(_ names: some Sequence<String>) {
		listed.formUnion(names)
	}

	mutating func formUnion(_ other: NamesBoundInMockTree) {
		listed.formUnion(other.listed)
		beneath += other.beneath
	}

	func union(_ names: some Sequence<String>) -> NamesBoundInMockTree {
		var union = self
		union.formUnion(names)
		return union
	}

	func union(_ other: NamesBoundInMockTree) -> NamesBoundInMockTree {
		var union = self
		union.formUnion(other)
		return union
	}

	/// Every name, sorted: only for a test that observes them, since it lists what mocks share.
	func sortedForObservation() -> [String] {
		beneath.reduce(into: listed) { names, beneath in
			switch beneath.names {
			case let .rows(states):
				for state in states {
					names.formUnion(beneath.table.rows.columns(of: state).map { beneath.table.names[Int($0)] })
				}
			case let .joined(words):
				for (word, bits) in words {
					names.formUnion((0..<Int32(64)).filter { bits & 1 << UInt64($0) != 0 }.map { beneath.table.names[Int(word * 64 + $0)] })
				}
			}
		}.sorted()
	}

	private var listed: Set<String>
	private var beneath = [(table: Table, names: SharedNames)]()

	/// Names of a table.
	private enum SharedNames {
		/// Those the rows of a few states hold, each of which a question asks.
		case rows([Int32])
		/// Those the rows of many states hold together, a bit per name, by word.
		case joined([Int32: UInt64])

		/// Joining rows reads every word of each, which pays where a question would ask more rows than this.
		static let maximumStatesAskedForEachName = 8
	}
}
