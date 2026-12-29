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

/// What types beneath a place of a public mock get, where a test may set their value apart from what the place holds.
///
/// A type may instantiate a value only if available where nothing in the module builds it. An app gives it `nil`, and a public
/// mock takes a builder for it, as it does for every open place. Where another type receives the same value under a rename,
/// the mock takes an override of it too, under a name of its own. As in SafeDI 2.4.6, that override reaches the types beneath
/// the place, but not the type that declares it. Without the override they get what the builder of the place gives.
/// The builders of places beneath it (`TypeBody.Read.isHandedToPlace`) and a rename of the optional
/// (`TypeBody.ReadValue.isRenamedAsOptional`) get what the place holds, as in 2.4.6. In a loop, some later rounds get the
/// override where 2.4.6 gives what the place holds, as in mocks that are not public. `GraphFuzzerSetMockValueBesidePlaceDraw`
/// judges the values.
extension TypeBodies {
	/// Names each item that stands for a place's value beneath its type (`TypeBody.Item.Kind.besidePlace`) apart from all that
	/// its body binds. The work grows with the items of the bodies that have one.
	mutating func nameItemsBesidePlaces() {
		for index in bodies.indices where bodies[index].bindsBesidePlace {
			let body = bodies[index]
			GenerationWork.record(body.items.count + body.forwarded.count, by: .answeringReadsFromAbove)
			var names = Set(body.items.map { body.name(of: $0.property) } + body.forwarded.indices.map(body.boundName(ofForwarded:)))
			for (spot, item) in body.items.enumerated() {
				guard case .besidePlace = item.kind else { continue }
				let name = InventedName(.besidePlace, of: item.property.label).free { names.contains($0) }
				names.insert(name)
				bodies[index].items[spot] = TypeBody.Item(property: Property(label: name, typeDescription: item.property.typeDescription), kind: item.kind, dependency: item.dependency, loop: item.loop)
			}
		}
	}

	/// Marks each body on the way to one with such an item (`TypeBody.isAboveBesidePlace`). What a type on that way is forwarded or
	/// builds itself as an optional doesn’t hide the mock’s override from the types beneath the place, nor does it reach them.
	///
	/// The work grows with the bodies and their calls, in a module that has such a place.
	mutating func markBodiesAbovePlaces() {
		var pending = bodies.indices.filter { bodies[$0].bindsBesidePlace }
		guard !pending.isEmpty else { return }
		var callers = [Int: [Int]]()
		var steps = bodies.count
		for (index, body) in bodies.enumerated() {
			steps += body.calls.count
			for call in body.calls {
				callers[Int(call.body), default: []].append(index)
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		while let called = pending.popLast() {
			for caller in callers[called, default: []] where !bodies[caller].isAboveBesidePlace {
				bodies[caller].isAboveBesidePlace = true
				pending.append(caller)
			}
		}
	}

	/// Hands the types beneath a place what the place holds, and nothing beside it, where no mock hands the place's type an
	/// override for them, so that its function binds no second value.
	///
	/// The work grows with what the bodies' calls hand and their reads, in a module that has such a place.
	mutating func leaveOutOverridesBesidePlaces() {
		guard bodies.contains(where: \.bindsBesidePlace) else { return }
		var rowsHandedOn = [RowOfBody: [RowOfBody]]()
		var given = Set<RowOfBody>()
		var steps = 0
		for (index, body) in bodies.enumerated() {
			for call in body.calls {
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					let called = RowOfBody(body: Int(call.body), row: row)
					switch answer {
					case let .row(above): rowsHandedOn[RowOfBody(body: index, row: Int(above)), default: []].append(called)
					case .nothing, .notBoundYet: break
					case .item, .made, .forwarded, .field, .handed, .level: given.insert(called)
					}
				}
			}
		}
		var pending = Array(given)
		while let row = pending.popLast() {
			pending += rowsHandedOn[row, default: []].filter { given.insert($0).inserted }
		}
		for index in bodies.indices where bodies[index].bindsBesidePlace {
			let withoutOverride = Set(bodies[index].reads.indices.compactMap { read -> Int32? in
				guard case .besidePlace? = bodies[index].item(at: bodies[index].reads[read].spot)?.kind, case let .row(row) = bodies[index].reads[read].answer, !given.contains(RowOfBody(body: index, row: Int(row))) else { return nil }
				bodies[index].reads[read].answer = .nothing
				return bodies[index].reads[read].spot
			})
			func ofPlace(_ answer: TypeBody.Answer) -> TypeBody.Answer {
				if case let .item(item) = answer, withoutOverride.contains(item) {
					.item(item - 1)
				} else {
					answer
				}
			}
			steps += bodies[index].reads.count
			for read in bodies[index].reads.indices {
				bodies[index].reads[read].answer = ofPlace(bodies[index].reads[read].answer)
			}
			for call in bodies[index].calls.indices {
				bodies[index].calls[call].answers = bodies[index].calls[call].answers.map(ofPlace)
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}
}

extension TypeBody {
	/// The item at `spot`, or `nil` where the type's own initializer reads there.
	func item(at spot: Int32) -> Item? {
		items.indices.contains(Int(spot)) ? items[Int(spot)] : nil
	}

	/// The read of the override that types beneath get in front of what the place at `item` holds, or `nil` where the item is no
	/// such place.
	func readBesidePlace(_ item: Int32) -> Int? {
		if case let .besidePlace(read)? = self.item(at: item + 1)?.kind {
			Int(read)
		} else {
			nil
		}
	}

	/// Whether no type reads the item at `spot`, which stands for a place's value beneath the body's type.
	func isUnreadBesidePlace(at spot: Int) -> Bool {
		if case let .besidePlace(read) = items[spot].kind {
			reads[Int(read)].answer == .nothing
		} else {
			false
		}
	}
}
