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

/// What the bodies of a module’s library types do with the values they are handed (`BodySteps`), as the module’s file holds it:
/// each name once, and all else as numbers.
public struct StoredBodySteps: Codable, Equatable, Sendable {
	public init(names: [String], numbers: [Int]) {
		self.names = names
		self.numbers = numbers
	}

	public let names: [String]
	public let numbers: [Int]
}

extension StoredBodySteps {
	struct Writer {
		private(set) var names = [String]()
		private(set) var numbers = [Int]()
		private var indexByName = [String: Int]()

		mutating func write(_ number: Int) {
			numbers.append(number)
		}

		mutating func write(_ flag: Bool) {
			numbers.append(flag ? 1 : 0)
		}

		mutating func write(_ name: String) {
			if let index = indexByName[name] {
				numbers.append(index)
			} else {
				indexByName[name] = names.count
				numbers.append(names.count)
				names.append(name)
			}
		}

		mutating func write<Element>(_ list: [Element], _ writeElement: (inout Self, Element) -> Void) {
			numbers.append(list.count)
			for element in list {
				writeElement(&self, element)
			}
		}

		mutating func write<Wrapped>(_ optional: Wrapped?, _ writeWrapped: (inout Self, Wrapped) -> Void) {
			numbers.append(optional == nil ? 0 : 1)
			if let optional {
				writeWrapped(&self, optional)
			}
		}
	}

	struct Reader {
		struct Malformed: Error {}

		init(_ stored: StoredBodySteps) {
			self.stored = stored
		}

		private let stored: StoredBodySteps
		private var position = 0

		mutating func number() throws -> Int {
			guard stored.numbers.indices.contains(position) else { throw Malformed() }
			position += 1
			return stored.numbers[position - 1]
		}

		mutating func flag() throws -> Bool {
			try number() == 1
		}

		mutating func name() throws -> String {
			let index = try number()
			guard stored.names.indices.contains(index) else { throw Malformed() }
			return stored.names[index]
		}

		mutating func list<Element>(_ readElement: (inout Self) throws -> Element) throws -> [Element] {
			let count = try number()
			var list = [Element]()
			var read = 0
			while read < count {
				try list.append(readElement(&self))
				read += 1
			}
			return list
		}

		mutating func optional<Wrapped>(_ readWrapped: (inout Self) throws -> Wrapped) throws -> Wrapped? {
			try flag() ? readWrapped(&self) : nil
		}
	}
}

extension BodySteps {
	var stored: StoredBodySteps {
		var writer = StoredBodySteps.Writer()
		func write(_ answer: Answer, to writer: inout StoredBodySteps.Writer) {
			switch answer {
			case let .item(item): writer.write(0); writer.write(item)
			case let .made(item): writer.write(1); writer.write(item)
			case let .forwarded(position): writer.write(2); writer.write(position)
			case let .field(field): writer.write(3); writer.write(field)
			case let .row(row): writer.write(4); writer.write(row)
			case let .handed(call, row): writer.write(5); writer.write(call); writer.write(row)
			case let .level(use): writer.write(6); writer.write(use)
			case .nothing: writer.write(7)
			case .notBoundYet: writer.write(8)
			}
		}
		writer.write(bodies) { writer, body in
			let kind = switch body.kind {
			case .type: 0
			case .libraryCall: 1
			case .level: 2
			case .placeBuilder: 3
			}
			writer.write(kind)
			writer.write(body.type)
			writer.write(body.dependencies) { writer, dependency in
				writer.write(dependency.label)
				writer.write(dependency.key)
				writer.write(dependency.from)
				writer.write(dependency.type)
				let source = switch dependency.source {
				case .instantiated: 0
				case .received: 1
				case .forwarded: 2
				}
				writer.write(source)
				writer.write(dependency.isBuilder)
			}
			writer.write(body.forwardedLabels) { $0.write($1) }
			writer.write(body.forwardedDependencies) { $0.write($1) }
			writer.write(body.items) { writer, item in
				switch item.kind {
				case let .built(body, call): writer.write(0); writer.write(body); writer.write(call)
				case let .alias(read): writer.write(1); writer.write(read)
				case .unavailable: writer.write(2)
				case let .place(use): writer.write(3); writer.write(use)
				case .other: writer.write(4)
				}
				writer.write(item.dependency)
				writer.write(item.first) { $0.write($1) }
			}
			writer.write(body.reads) { write($1.answer, to: &$0); $0.write($1.dependency) }
			writer.write(body.calls) { writer, call in
				writer.write(call.spot)
				writer.write(call.body)
				writer.write(call.answers) { write($1, to: &$0) }
			}
			writer.write(body.uses) { writer, use in
				write(use.answer, to: &writer)
				writer.write(use.way) { $0.write($1) }
				writer.write(use.member) { $0.write($1) }
				writer.write(use.levelsHeldByMember)
				writer.write(use.made) { writer, parts in
					writer.write(parts) { writer, members in
						writer.write(members) { writer, member in
							switch member {
							case let .read(way): writer.write(0); writer.write(way) { $0.write($1) }
							case let .made(part, outer): writer.write(1); writer.write(part); writer.write(outer) { $0.write($1) }
							}
						}
					}
				}
				writer.write(use.madeAround) { writer, keys in writer.write(keys) { $0.write($1) } }
				writer.write(use.heldInMade)
				writer.write(use.madeAroundMember) { writer, keys in writer.write(keys) { $0.write($1) } }
				writer.write(use.fields) { $0.write($1) }
				writer.write(use.fillersMember) { $0.write($1) }
				writer.write(use.fillersMemberTakesValues)
				writer.write(use.isFunction)
			}
			writer.write(body.rows)
			writer.write(body.placeBuilder)
			writer.write(body.arguments) { writer, argument in
				writer.write(argument.label)
				writer.write(argument.read) { $0.write($1) }
			}
			writer.write(body.builders) { $0.write($1.key); $0.write($1.spot) }
			writer.write(body.positionByBuilder.sorted { $0.key < $1.key }) { $0.write($1.key); $0.write($1.value) }
		}
		writer.write(roots.sorted { $0.key < $1.key }) { $0.write($1.key); $0.write($1.value) }
		writer.write(enums.sorted { $0.key < $1.key }) { writer, scopeEnum in
			writer.write(scopeEnum.key)
			writer.write(scopeEnum.value) { writer, held in writer.write(held) { $0.write($1) } }
		}
		return StoredBodySteps(names: writer.names, numbers: writer.numbers)
	}

	/// - Throws: Where the file holds something else than a module’s run writes.
	init(_ stored: StoredBodySteps) throws {
		typealias Reader = StoredBodySteps.Reader
		func answer(_ reader: inout Reader) throws -> Answer {
			switch try reader.number() {
			case 0: try .item(reader.number())
			case 1: try .made(reader.number())
			case 2: try .forwarded(reader.number())
			case 3: try .field(reader.number())
			case 4: try .row(reader.number())
			case 5: try .handed(reader.number(), reader.number())
			case 6: try .level(reader.number())
			case 7: .nothing
			case 8: .notBoundYet
			default: throw Reader.Malformed()
			}
		}
		var reader = Reader(stored)
		bodies = try reader.list { reader in
			let kinds = [Kind.type, .libraryCall, .level, .placeBuilder]
			let kind = try reader.number()
			guard kinds.indices.contains(kind) else { throw Reader.Malformed() }
			return try Body(
				kind: kinds[kind],
				type: reader.name(),
				dependencies: reader.list { reader in
					let (label, key, from, type) = try (reader.name(), reader.name(), reader.name(), reader.name())
					let sources = [Dependency.Source.instantiated, .received, .forwarded]
					let source = try reader.number()
					guard sources.indices.contains(source) else { throw Reader.Malformed() }
					return try Dependency(label: label, key: key, from: from, type: type, source: sources[source], isBuilder: reader.flag())
				},
				forwardedLabels: reader.list { try $0.name() },
				forwardedDependencies: reader.list { try $0.number() },
				items: reader.list { reader in
					let kind: Item.Kind = switch try reader.number() {
					case 0: try .built(body: reader.number(), call: reader.number())
					case 1: try .alias(read: reader.number())
					case 2: .unavailable
					case 3: try .place(use: reader.number())
					default: .other
					}
					return try Item(kind: kind, dependency: reader.number(), first: reader.list { try $0.number() })
				},
				reads: reader.list { try Read(answer: answer(&$0), dependency: $0.number()) },
				calls: reader.list { try Call(spot: $0.number(), body: $0.number(), answers: $0.list(answer)) },
				uses: reader.list { reader in
					try Use(
						answer: answer(&reader),
						way: reader.list { try $0.number() },
						member: reader.optional { try $0.number() },
						levelsHeldByMember: reader.number(),
						made: reader.optional { reader in
							try reader.list { reader in
								try reader.list { reader in
									try reader.number() == 0 ? .read(reader.list { try $0.number() }) : .made(part: reader.number(), outer: reader.list { try $0.name() })
								}
							}
						},
						madeAround: reader.optional { reader in try reader.list { try $0.name() } },
						heldInMade: reader.number(),
						madeAroundMember: reader.optional { reader in try reader.list { try $0.name() } },
						fields: reader.list { try $0.number() },
						fillersMember: reader.optional { try $0.number() },
						fillersMemberTakesValues: reader.flag(),
						isFunction: reader.flag(),
					)
				},
				rows: reader.number(),
				placeBuilder: reader.number(),
				arguments: reader.list { reader in try Argument(label: reader.name(), read: reader.optional { try $0.number() }) },
				builders: reader.list { try Builder(key: $0.name(), spot: $0.number()) },
				positionByBuilder: Dictionary(reader.list { try ($0.name(), $0.number()) }) { first, _ in first },
			)
		}
		roots = try Dictionary(reader.list { try ($0.name(), $0.number()) }) { first, _ in first }
		enums = try Dictionary(reader.list { reader in try (reader.name(), reader.list { reader in try reader.list { try $0.name() } }) }) { first, _ in first }
	}
}
