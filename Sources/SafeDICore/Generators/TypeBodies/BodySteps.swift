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

/// What the bodies of one module (`TypeBodies`) do with the values that they are handed, with nothing of how it is spelled: enough
/// for `LoopValueWalk` to follow each value of an app through the code of its modules.
struct BodySteps: Sendable {
	/// Where a body finds a value (`TypeBody.Answer`).
	enum Answer: Sendable {
		case item(Int)
		case forwarded(Int)
		case field(Int)
		case row(Int)
		case handed(call: Int, row: Int)
		case level(use: Int)
		case nothing
	}

	/// What the body makes (`TypeBody.Kind`).
	enum Kind: CaseIterable, Sendable {
		case type
		case libraryCall
		case level
		case placeBuilder
	}

	/// A dependency of the type that the body is of.
	struct Dependency: Sendable {
		enum Source: Equatable, Sendable {
			case instantiated
			case received
			/// Received as the property of this key, which has another name.
			case renamed(from: String)
			case forwarded
		}

		init(label: String, type: String, isBuilder: Bool, source: Source) {
			self.label = label
			self.type = type
			self.isBuilder = isBuilder
			self.source = source
			key = Self.key(label: label, type: type, isBuilder: isBuilder)
		}

		let label: String
		/// The type that is built, without its wrapper, `any` or optional.
		let type: String
		let isBuilder: Bool
		let source: Source
		/// What the property goes by: its label, with its type.
		let key: String

		/// The key of what a type above declares for this dependency, where it is received.
		var keyAbove: String? {
			switch source {
			case .received: key
			case let .renamed(from): from
			case .instantiated, .forwarded: nil
			}
		}

		static func key(label: String, type: String, isBuilder: Bool) -> String {
			"\(label)|\(isBuilder ? "b" : "")\(type)"
		}

		static func key(of property: Property) -> String {
			key(label: property.label, type: builtType(of: property.typeDescription), isBuilder: property.propertyType.isAnyInstantiator)
		}

		static func builtType(of type: TypeDescription) -> String {
			type.unwrapped.asInstantiatedType.unwrapped.asInstantiatedType.withoutAny.asSource
		}
	}

	/// What a body binds, or what a member of a level returns.
	struct Item: Sendable {
		enum Kind: Sendable {
			case built(body: Int, call: Int)
			case alias(read: Int)
			case place(use: Int)
			case unavailable
			/// What only the body of a mock binds.
			case ofMock
		}

		let kind: Kind
		let dependency: Int
		/// When the item is bound among its siblings where none waits for another (`SiblingOrder.Start`).
		let start: Int
		/// The items that this one waits for in every order of the type's properties.
		let waitsFor: [Int]
	}

	struct Read: Sendable {
		let answer: Answer
		let dependency: Int
	}

	/// A call that an item makes, with what it hands each row of the body it calls.
	struct Call: Sendable {
		let item: Int
		let body: Int
		let answers: [Answer]
		/// Whether the call hands `nil` where some type beneath requires a value, which Swift rejects wherever its type isn't optional.
		let leavesOutRequiredValue: Bool
	}

	/// What a member of a level that the code makes returns (`TypeBody.MadeLevel`).
	enum MadeMember: Sendable {
		/// What this way of members leads to from the level that the made one is made from.
		case read([Int])
		/// The part of this index, inside a level of each of these keys.
		case made(part: Int, outer: [String])
	}

	/// How a body reads a level (`TypeBody.LevelUse`), each member by its position.
	struct LevelUse: Sendable {
		let answer: Answer
		let way: [Int]
		let member: Int?
		let made: [[MadeMember]]?
		let madeAround: [String]?
		let levelsHeldInMade: Int
		let madeAroundMember: [String]?
		let levelsHeldByMember: Int
		let fields: [Int]
		let memberOfFillersLevel: Int?
		/// Whether the walk can't follow the use: it takes a function of the level, or hands a filler's own level values.
		let isFunction: Bool
		/// The item that the use is made for, and the other item of the type whose own level it reads.
		let levelOfSibling: (reader: Int, sibling: Int)?
	}

	/// What a call of a library type hands its initializer: what a read finds, or something else that the call binds.
	struct Argument: Sendable {
		let label: String
		let read: Int?
	}

	/// What a call of a library type fills: the level of this key, by the item that holds it.
	struct Builder: Sendable {
		let key: String
		let item: Int
	}

	struct Body: Sendable {
		let kind: Kind
		let type: String
		let dependencies: [Dependency]
		let forwardedLabels: [String]
		let forwardedDependencies: [Int]
		let items: [Item]
		let reads: [Read]
		let calls: [Call]
		let uses: [LevelUse]
		let rowCount: Int
		/// The body of what a level's place builder hands on, or a negative number for a level without one.
		let placeBuilder: Int
		let arguments: [Argument]
		let builders: [Builder]
		/// Among the values that a library type is forwarded, the position of each level that its caller hands it, by the level's key.
		let positionByBuilder: [String: Int]

		/// The dependency of this index, or `nil` for an item or a forwarded value that is none, as what holds a level.
		func dependency(at index: Int) -> Dependency? {
			dependencies.indices.contains(index) ? dependencies[index] : nil
		}
	}

	let bodies: [Body]
	/// The body of each library type that the module declares, by its type.
	let roots: [String: Int]
	/// The keys of the levels that each case of a level holds, by the level's key.
	let levelsHeldByCase: [String: [[String]]]
	/// Whether a library's `@Sendable` level offers a place's levels with fewer values than its plain one does, and the library enters a
	/// loop at two types. Which of the two levels a function of the loop takes then depends on the type that the loop is entered at first,
	/// which is the order of the properties, so an app that is right with the one can be wrong with the other.
	let choosesLevelsByPropertyOrder: Bool
}

extension BodySteps {
	init(of module: TypeBodies, in declarations: TypeFactsModuleDeclarations) {
		func answer(_ answer: TypeBody.Answer) -> Answer {
			switch answer {
			case let .item(item), let .made(item): .item(Int(item))
			case let .forwarded(position): .forwarded(Int(position))
			case let .field(_, field): .field(Int(field))
			case let .row(row): .row(Int(row))
			case let .handed(call, row): .handed(call: Int(call), row: Int(row))
			case let .level(use): .level(use: Int(use))
			// A read of what isn't bound yet is an error of its own.
			case .nothing, .notBoundYet: .nothing
			}
		}
		var levelsHeldByCase = [String: [[String]]]()
		var scopeEnumsByKey = [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]()
		func add(_ scopeEnum: SeamSignature.ScopeEnum) {
			scopeEnumsByKey[scopeEnum.key] = scopeEnum
			levelsHeldByCase[scopeEnum.key.spelling] = scopeEnum.cases.map { $0.levelsHeld.map(\.spelling) }
		}
		for library in module.libraries.values {
			library.enumsByKey.values.forEach(add)
		}
		var typesSeen = Set<TypeDescription>()
		var bodies = [Body]()
		var roots = [String: Int]()
		for (index, body) in module.bodies.enumerated() {
			let concreteType = body.scope.instantiable.concreteInstantiable
			let type = concreteType.asSource
			if typesSeen.insert(concreteType).inserted {
				body.scope.calledBuilders?.enumsByKey.values.forEach(add)
			}
			for use in body.levelUses {
				use.way.forEach { add($0.scopeEnum) }
				(use.member?.scopeEnum).map(add)
				(use.memberOfFillersLevel?.scopeEnum).map(add)
				use.made?.parts.forEach { add($0.scopeEnum) }
			}
			var order = TypeFactsModuleDeclarations.OrderInEveryPropertyOrder()
			let kind: Kind
			switch body.kind {
			case .type:
				kind = .type
				let starts = body.library.flatMap { module.libraries[$0] }?.propertiesStartingLast[concreteType] ?? [:]
				order = declarations.orderInEveryPropertyOrder(of: Int(body.declaration), startingAfterSiblings: starts)
			case .libraryCall: kind = .libraryCall
			case .level: kind = .level
			case .placeBuilder: kind = .placeBuilder
			}
			let itemByProperty = Dictionary(body.items.enumerated().map { ($1.property, $0) }) { first, _ in first }
			let itemByLabel = Dictionary(body.items.enumerated().map { ($1.property.label, $0) }) { first, _ in first }
			if body.isRoot {
				roots[type] = index
			}
			bodies.append(Body(
				kind: kind,
				type: type,
				dependencies: body.scope.instantiable.dependencies.map(Dependency.init),
				forwardedLabels: body.forwarded.map(\.label),
				forwardedDependencies: body.forwardedDependencies.map(Int.init),
				items: body.items.map { item in
					let kind: Item.Kind = switch item.kind {
					case let .built(body, call, _): .built(body: Int(body), call: Int(call))
					case let .alias(_, read, _, _): .alias(read: Int(read))
					case let .place(use): .place(use: Int(use))
					case .unavailable: .unavailable
					case .evaluated, .keptByLoop: .ofMock
					}
					return Item(
						kind: kind,
						dependency: Int(item.dependency),
						start: order.starts[item.property]?.rawValue ?? 0,
						waitsFor: order.waits[item.property, default: []].compactMap { itemByProperty[$0] }.sorted(),
					)
				},
				reads: body.reads.map { Read(answer: answer($0.answer), dependency: Int($0.dependency)) },
				calls: body.calls.map { call in
					let answers = call.answers.map(answer)
					return Call(
						item: Int(call.spot),
						body: Int(call.body),
						answers: answers,
						leavesOutRequiredValue: zip(answers, module.bodies[Int(call.body)].rows).contains { answer, row in
							if case .nothing = answer {
								row.isRequired
							} else {
								false
							}
						},
					)
				},
				uses: body.levelUses.map { use in
					let caseRead = (use.way.first.map { $0.scopeEnum.cases[$0.position] } ?? use.member.map { $0.scopeEnum.cases[$0.position] })?.name
					let sibling = kind == .type ? caseRead.flatMap { itemByLabel[$0] } : nil
					return LevelUse(use, answer: answer(use.answer), levelOfSibling: sibling.flatMap { $0 == Int(use.spot) ? nil : (Int(use.spot), $0) })
				},
				rowCount: body.rows.count,
				placeBuilder: Int(body.placeBuilder),
				arguments: body.arguments.map { argument in
					switch argument {
					case let .read(label, read), let .levelWithoutScope(label, read): Argument(label: label, read: Int(read))
					case let .bound(label, _): Argument(label: label, read: nil)
					}
				},
				builders: body.builderArguments.map { Builder(key: $0.enumKey.spelling, item: Int($0.spot)) },
				positionByBuilder: Dictionary(body.positionByBuilder.map { ($0.spelling, Int($1)) }) { first, _ in first },
			))
		}
		let offersLevelsWithFewerValues = scopeEnumsByKey.values.contains { scopeEnum in
			!scopeEnum.key.isSendable && scopeEnumsByKey[scopeEnum.key.ofSendableFamily]?.handsFewerValues(than: scopeEnum) == true
		}
		self.init(bodies: bodies, roots: roots, levelsHeldByCase: levelsHeldByCase, choosesLevelsByPropertyOrder: offersLevelsWithFewerValues && Self.enterLoopTwice(bodies))
	}

	/// Whether two properties of one of the module's types lead into the same loop of `bodies`.
	private static func enterLoopTwice(_ bodies: [Body]) -> Bool {
		let bodiesBuilt = bodies.map { body in
			body.items.compactMap { item -> Int? in
				if case let .built(built, _) = item.kind {
					built
				} else {
					nil
				}
			}
		}
		let components = ScopeGenerator.stronglyConnectedComponents(of: bodiesBuilt.map(Set.init))
		let sizes = components.reduce(into: [Int: Int]()) { $0[$1, default: 0] += 1 }
		return zip(bodies, bodiesBuilt).contains { body, built in
			let loops = built.map { components[$0] }.filter { sizes[$0, default: 0] > 1 }
			return body.kind == .type && Set(loops).count < loops.count
		}
	}
}

extension SeamSignature.ScopeEnum {
	/// Whether a case of this enum hands on fewer values than the case of the same name of `plainEnum`, the enum of the same places.
	fileprivate func handsFewerValues(than plainEnum: Self) -> Bool {
		let labelsByCase = Dictionary(cases.map { ($0.name, Set($0.values?.fields.map(\.property.label) ?? [])) }) { first, _ in first }
		return plainEnum.cases.contains { plainCase in
			guard let values = plainCase.values, let labels = labelsByCase[plainCase.name] else { return false }
			return values.fields.contains { !labels.contains($0.property.label) }
		}
	}
}

extension BodySteps.Dependency {
	fileprivate init(_ dependency: Dependency) {
		let source: Source = switch dependency.source {
		case .instantiated: .instantiated
		case .received: .received
		case let .aliased(fulfillingProperty, _, _): .renamed(from: Self.key(of: fulfillingProperty))
		case .forwarded: .forwarded
		}
		self.init(
			label: dependency.property.label,
			type: Self.builtType(of: dependency.property.typeDescription),
			isBuilder: dependency.property.propertyType.isAnyInstantiator,
			source: source,
		)
	}
}

extension BodySteps.LevelUse {
	fileprivate init(_ use: TypeBody.LevelUse, answer: BodySteps.Answer, levelOfSibling: (reader: Int, sibling: Int)?) {
		self.answer = answer
		self.levelOfSibling = levelOfSibling
		way = use.way.map(\.position)
		member = use.member?.position
		made = use.made?.parts.map { part in
			part.members.map { member in
				switch member {
				case let .read(way): .read(way.map(\.position))
				case let .made(part, outer): .made(part: part, outer: outer.map(\.spelling))
				}
			}
		}
		madeAround = use.levelMadeAround?.keys.map(\.spelling)
		levelsHeldInMade = use.levelsHeldInMade
		madeAroundMember = use.levelMadeAroundMember?.keys.map(\.spelling)
		levelsHeldByMember = (use.member ?? use.memberOfFillersLevel).map { $0.scopeEnum.cases[$0.position].levelsHeld.count } ?? 0
		fields = use.fields.map(Int.init)
		memberOfFillersLevel = use.memberOfFillersLevel?.position
		let takesValuesOfFiller = use.memberOfFillersLevel.map { $0.scopeEnum.cases[$0.position].values?.fields.isEmpty == false } ?? false
		isFunction = use.valuesOfFunction > 0 || use.callsWithForwarded || use.structOfForwarded != nil || takesValuesOfFiller
	}
}
