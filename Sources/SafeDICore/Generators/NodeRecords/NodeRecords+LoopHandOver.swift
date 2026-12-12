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

extension NodeRecords {
	/// What each call into a member function of a mock's loop of builders hands it, as 2.4.5 reads it: for each member
	/// whose function makes a mate again (the reader), each mate it makes again (the value: the mate's configuration, which
	/// the reader hands the mate's function), and each call edge into the reader, the source 2.4.5 reads that value from,
	/// the nearest declaration of the mate along the caller's own path. 2.4.5 lays a loop out as a tree, so each place of a
	/// member reads what its own path gives it; these records give each member one function, which reads one value for
	/// every call, so the value is right for every call where every edge's source is one source.
	///
	/// Made once per loop where the world's loop levels are found (`mockLoopLevels(in:)`), with one walk over the loop's
	/// members, their call edges and the declarations above each edge up to the nearest one of each value, counted as
	/// `GenerationWork.Step.layingOutLoopHandOver`. Holds only declaration IDs, for as long as the world's records are made.
	struct MockLoopHandOver: Sendable {
		/// Where 2.4.5 reads a value along one call edge.
		enum Source: Hashable, Sendable {
			/// `mock()`'s own field: the mock root declares the value as its child `edge`.
			case mockField(edge: DeclarationID)
			/// The field of `level`'s configuration, a level other than the mock root that declares the value as `edge`: what
			/// the caller's binding of the level hands on.
			case levelField(level: DeclarationID, edge: DeclarationID)
			/// No override: `level` declares the value as `edge` and leaves it out of its configuration, so the mate is made
			/// with none, as 2.4.5 makes it beneath the edge left out.
			case leftOut(level: DeclarationID, edge: DeclarationID)
			/// No declaration of the value above the caller, which no accepted graph has: told apart from every source, so a
			/// reader with such an edge agrees on none.
			case noDeclaration
		}

		/// A call edge into a reader's function.
		enum Edge: Hashable, Sendable {
			/// The place of the reader in `parent`'s body.
			case place(parent: DeclarationID)
			/// The rebinding of the reader in the function of `caller`, a member of the loop that makes it again: 2.4.5 reads
			/// there the binding of the reader nearest above the caller, so the edge's sources are that binding's place's.
			case rebinding(caller: DeclarationID)
		}

		/// A reader and a value it reads.
		struct Key: Hashable, Sendable {
			let reader: DeclarationID
			let value: DeclarationID
		}

		/// One edge's source of a key's value.
		struct Entry: Hashable, Sendable {
			let edge: Edge
			let source: Source
		}

		/// The entries of each reader's values, its edges in the order they are found: place edges in the order of the
		/// reader's parents, then rebinding edges in declaration order of the callers.
		var entriesByKey = [Key: [Entry]]()
		/// The label of each key's value, by which the loop's level hands it a field.
		var valueLabelByKey = [Key: String]()
		/// The keys whose readers' functions read the value of `mock()`'s own field directly rather than of the level they
		/// are handed (`NodeRecords.markReadsOfMockFieldDirectly(_:in:slots:)`): every edge agrees on it, and a level of the
		/// loop other than the mock root builds a member under the value's label, whose argument may carry another field
		/// to the reader.
		var readsMockFieldDirectly = Set<Key>()

		/// The one source every edge of `key` reads its value from, or `nil` where two edges differ.
		func agreedSource(of key: Key) -> Source? {
			guard let entries = entriesByKey[key], let first = entries.first?.source else { return nil }
			return entries.allSatisfy { $0.source == first } ? first : nil
		}

		/// The mock root's child `mock()`'s own field holds the value of `key` from, where every edge of the key agrees on it.
		func agreedMockField(of key: Key) -> DeclarationID? {
			guard case let .mockField(edge) = agreedSource(of: key) else { return nil }
			return edge
		}

		/// Whether every edge of every key whose value is labeled `label` reads `mock()`'s own field: a level's argument then
		/// serves every reader of that field with `mock()`'s own, whatever the level builds. True where no reader reads it.
		func everyReaderAgreesOnMockField(ofLabel label: String) -> Bool {
			entriesByKey.keys.allSatisfy { key in
				valueLabelByKey[key] != label || agreedMockField(of: key) != nil
			}
		}

		/// Whether some reader reads a value labeled `label`.
		func hasReader(ofLabel label: String) -> Bool {
			valueLabelByKey.values.contains(label)
		}
	}

	/// The hand-over table of the loop whose members are `component` (`MockLoopHandOver`): one entry per reader, value
	/// and call edge into the reader. A value's nearest declaration above a declaration is found by one walk up its
	/// parents, which stops at each declaration of the value it meets, remembered per declaration and value for the
	/// loop, so the work is the loop's edges times the values each reader reads, plus the declarations those walks visit.
	static func mockLoopHandOver(ofComponent component: [DeclarationID], in world: some NodeRecordMockLoopFacts) -> MockLoopHandOver {
		var handOver = MockLoopHandOver()
		let members = Set(component)
		var nearestByStartAndValue = [MockLoopHandOver.Key: [MockLoopHandOver.Source]]()
		var work = 0
		// The sources of `value` nearest above `start`, `start` included: each declaration of the value met first on a
		// walk up the parents from `start`, in the order the walk meets them.
		func nearestSources(of value: DeclarationID, from start: DeclarationID) -> [MockLoopHandOver.Source] {
			let memoKey = MockLoopHandOver.Key(reader: start, value: value)
			if let found = nearestByStartAndValue[memoKey] {
				return found
			}
			let property = world.property(of: value)
			let type = world.scope(of: value).instantiable.concreteInstantiable
			var sources = [MockLoopHandOver.Source]()
			var visited: Set<DeclarationID> = [start]
			var unvisited = [start]
			var next = 0
			while next < unvisited.count {
				let declaration = unvisited[next]
				next += 1
				work += 1
				let declared = world.edges(from: declaration).first { edge in
					world.property(of: edge)?.label == property?.label && world.scope(of: edge).instantiable.concreteInstantiable == type
				}
				if let declared {
					let source: MockLoopHandOver.Source = if declaration == world.rootDeclaration {
						.mockField(edge: declared)
					} else if mockConfigurationLeavesOut(declared, builtBy: declaration, in: world) {
						.leftOut(level: declaration, edge: declared)
					} else {
						.levelField(level: declaration, edge: declared)
					}
					if !sources.contains(source) {
						sources.append(source)
					}
				} else {
					for parent in world.parents(of: declaration) where visited.insert(parent.parent).inserted {
						unvisited.append(parent.parent)
					}
				}
			}
			let found = sources.isEmpty ? [MockLoopHandOver.Source.noDeclaration] : sources
			nearestByStartAndValue[memoKey] = found
			return found
		}
		// The members of the loop that make each member again, in declaration order.
		var callersByMember = [DeclarationID: [DeclarationID]]()
		for caller in component {
			for madeAgain in world.madeAgainByAnyVariant(from: caller) where members.contains(DeclarationID(madeAgain)) {
				callersByMember[DeclarationID(madeAgain), default: []].append(caller)
			}
		}
		for reader in component {
			for madeAgain in world.madeAgainByAnyVariant(from: reader) {
				let value = DeclarationID(madeAgain)
				let key = MockLoopHandOver.Key(reader: reader, value: value)
				guard handOver.entriesByKey[key] == nil, let label = world.property(of: value)?.label else { continue }
				var entries = [MockLoopHandOver.Entry]()
				for parent in world.parents(of: reader) {
					work += 1
					for source in nearestSources(of: value, from: parent.parent) {
						entries.append(MockLoopHandOver.Entry(edge: .place(parent: parent.parent), source: source))
					}
				}
				// A rebinding stands for the binding of the reader nearest above the caller: the reader's place at the level that
				// declares it there, whose sources it reads.
				for caller in callersByMember[reader] ?? [] {
					for callerParent in world.parents(of: caller) {
						work += 1
						for binding in nearestSources(of: reader, from: callerParent.parent) {
							let bindingLevel: DeclarationID? = switch binding {
							case .mockField: world.rootDeclaration
							case let .levelField(level, _), let .leftOut(level, _): level
							case .noDeclaration: nil
							}
							let sources = bindingLevel.map { nearestSources(of: value, from: $0) } ?? [.noDeclaration]
							for source in sources {
								entries.append(MockLoopHandOver.Entry(edge: .rebinding(caller: caller), source: source))
							}
						}
					}
				}
				handOver.entriesByKey[key] = entries
				handOver.valueLabelByKey[key] = label
			}
		}
		GenerationWork.record(work, by: .layingOutLoopHandOver)
		return handOver
	}
}
