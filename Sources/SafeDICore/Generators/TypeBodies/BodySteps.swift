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
			/// Built by the type of this position among the module's names, where the property names one (`fulfilledByType:`), or else by one
			/// that fulfills the property's type.
			case instantiated(by: Int?)
			case received
			/// Received as this property, which has another name.
			case renamed(from: Key)
			case forwarded
		}

		/// What a property goes by: its label, with the type that is built, without its wrapper, `any` or optional.
		struct Key: Hashable, Sendable {
			/// The positions of the label and of the type among the module's names (`BodySteps.names`).
			let label: Int
			let type: Int
			let isBuilder: Bool
		}

		let key: Key
		let isOptional: Bool
		/// Which wrapper holds the value, 0 for none: twice the position of the kind of property, and one more where what it wraps is
		/// optional. A wrapper received only if available is `nil` where the nearest declaration has another one or none.
		let wrapper: Int
		let source: Source

		var isBuilder: Bool {
			key.isBuilder
		}

		/// Whether the type that has the property makes its value.
		var isMadeByItsType: Bool {
			if case .instantiated = source {
				true
			} else {
				false
			}
		}

		/// The key of what a type above declares for this dependency, where it is received.
		var keyAbove: Key? {
			switch source {
			case .received: key
			case let .renamed(from): from
			case .instantiated, .forwarded: nil
			}
		}

		static func typeBuilt(of type: TypeDescription) -> TypeDescription {
			type.unwrapped.asInstantiatedType.unwrapped.asInstantiatedType.withoutAny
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
		/// The items that need this one themselves, so what this one builds gets `nil` for them.
		let leftNil: [Int]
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
		case made(part: Int, outer: [Int])
	}

	/// How a body reads a level (`TypeBody.LevelUse`), each member by its position and each key of a level by its position among the names.
	struct LevelUse: Sendable {
		let answer: Answer
		let way: [Int]
		let member: Int?
		let made: [[MadeMember]]?
		let madeAround: [Int]?
		let levelsHeldInMade: Int
		let madeAroundMember: [Int]?
		let levelsHeldByMember: Int
		let fields: [Int]
		let memberOfFillersLevel: Int?
		/// Whether the use is a function of what the library that fills the place is forwarded, which comes before the values of `valuesOfFunction`.
		let isFunction: Bool
		let valuesOfFunction: Int
		let callsWithForwarded: Bool
		/// The item that the use is made for, and the other item of the type whose own level it reads.
		let levelOfSibling: (reader: Int, sibling: Int)?
	}

	/// What a call of a library type hands its initializer: what a read finds, or something else that the call binds.
	struct Argument: Sendable {
		let label: Int
		let read: Int?
	}

	/// What a call of a library type fills: the level of this key, by the item that holds it.
	struct Builder: Sendable {
		let key: Int
		let item: Int
	}

	final class Body: Sendable {
		let kind: Kind
		let type: Int
		let dependencies: [Dependency]
		let forwardedLabels: [Int]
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
		let positionByBuilder: [(key: Int, position: Int)]

		init(kind: Kind, type: Int, dependencies: [Dependency], forwardedLabels: [Int], forwardedDependencies: [Int], items: [Item], reads: [Read], calls: [Call], uses: [LevelUse], rowCount: Int, placeBuilder: Int, arguments: [Argument], builders: [Builder], positionByBuilder: [(key: Int, position: Int)]) {
			self.kind = kind
			self.type = type
			self.dependencies = dependencies
			self.forwardedLabels = forwardedLabels
			self.forwardedDependencies = forwardedDependencies
			self.items = items
			self.reads = reads
			self.calls = calls
			self.uses = uses
			self.rowCount = rowCount
			self.placeBuilder = placeBuilder
			self.arguments = arguments
			self.builders = builders
			self.positionByBuilder = positionByBuilder
		}

		/// The dependency of this index, or `nil` for an item or a forwarded value that is none, as what holds a level.
		func dependency(at index: Int) -> Dependency? {
			dependencies.indices.contains(index) ? dependencies[index] : nil
		}
	}

	let bodies: [Body]
	/// The body of each library type that the module declares, by its type.
	let roots: [Int: Int]
	/// The keys of the levels that each case of a level holds, by the level's key.
	let levelsHeldByCase: [Int: [[Int]]]
	/// Every label, type and key that the bodies name, each once. Everything else holds its position here.
	let names: [String]
	/// Whether a type of the module leads into a loop at two types of the loop. The one that comes first in the order of its properties can
	/// decide which levels the loop's functions are handed, so an app that is right in one order can be wrong in another.
	let entersLoopAtTwoTypes: Bool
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
		var names = Names()
		var levelsHeldByCase = [Int: [[Int]]]()
		func add(_ scopeEnum: SeamSignature.ScopeEnum) {
			let key = names.position(of: scopeEnum.key.spelling)
			if levelsHeldByCase[key] == nil {
				levelsHeldByCase[key] = scopeEnum.cases.map { $0.levelsHeld.map { names.position(of: $0.spelling) } }
			}
		}
		for library in module.libraries.values {
			library.enumsByKey.values.forEach(add)
		}
		var typesSeen = Set<TypeDescription>()
		var bodies = [Body]()
		var roots = [Int: Int]()
		for (index, body) in module.bodies.enumerated() {
			let concreteType = body.scope.instantiable.concreteInstantiable
			let type = names.position(of: concreteType)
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
				dependencies: body.scope.instantiable.dependencies.map { Dependency($0, names: &names) },
				forwardedLabels: body.forwarded.map { names.position(of: $0.label) },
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
						leftNil: order.leftNil[item.property, default: []].compactMap { itemByProperty[$0] }.sorted(),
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
							switch answer {
							case .nothing: row.isRequired
							// Nothing hands the root what it reads from above.
							case .row: body.isRoot && row.isRequired
							case .item, .forwarded, .field, .handed, .level: false
							}
						},
					)
				},
				uses: body.levelUses.map { use in
					let caseRead = (use.way.first.map { $0.scopeEnum.cases[$0.position] } ?? use.member.map { $0.scopeEnum.cases[$0.position] })?.name
					let sibling = kind == .type ? caseRead.flatMap { itemByLabel[$0] } : nil
					return LevelUse(use, names: &names, answer: answer(use.answer), levelOfSibling: sibling.flatMap { $0 == Int(use.spot) ? nil : (Int(use.spot), $0) })
				},
				rowCount: body.rows.count,
				placeBuilder: Int(body.placeBuilder),
				arguments: body.arguments.map { argument in
					switch argument {
					case let .read(label, read), let .levelWithoutScope(label, read): Argument(label: names.position(of: label), read: Int(read))
					case let .bound(label, _): Argument(label: names.position(of: label), read: nil)
					}
				},
				builders: body.builderArguments.map { Builder(key: names.position(of: $0.enumKey.spelling), item: Int($0.spot)) },
				positionByBuilder: body.positionByBuilder.map { (key: $0.spelling, position: Int($1)) }.sorted { $0.key < $1.key }.map { (key: names.position(of: $0.key), position: $0.position) },
			))
		}
		self.init(bodies: bodies, roots: roots, levelsHeldByCase: levelsHeldByCase, names: names.all, entersLoopAtTwoTypes: Self.enterLoopAtTwoTypes(bodies))
	}

	/// The names of one module, each with its position.
	fileprivate struct Names {
		private(set) var all = [String]()
		private var positionByName = [String: Int]()
		private var positionByType = [TypeDescription: Int]()

		mutating func position(of name: String) -> Int {
			if let position = positionByName[name] {
				return position
			} else {
				let position = all.count
				all.append(name)
				positionByName[name] = position
				return position
			}
		}

		mutating func position(of type: TypeDescription) -> Int {
			if let position = positionByType[type] {
				return position
			} else {
				let position = position(of: type.asSource)
				positionByType[type] = position
				return position
			}
		}

		mutating func key(of property: Property) -> Dependency.Key {
			Dependency.Key(label: position(of: property.label), type: position(of: Dependency.typeBuilt(of: property.typeDescription)), isBuilder: property.propertyType.isAnyInstantiator)
		}
	}

	/// Whether one of the module's types outside a loop of `bodies` leads into it at two types of the loop.
	private static func enterLoopAtTwoTypes(_ bodies: [Body]) -> Bool {
		let bodiesBuilt = bodies.map { body in
			Set(body.items.compactMap { item in
				if case let .built(built, _) = item.kind {
					built
				} else {
					nil
				}
			})
		}
		let loops = ScopeGenerator.stronglyConnectedComponents(of: bodiesBuilt)
		let sizes = loops.reduce(into: [Int: Int]()) { $0[$1, default: 0] += 1 }
		return zip(bodies.indices, bodiesBuilt).contains { position, built in
			guard bodies[position].kind == .type else { return false }
			var typesByLoop = [Int: Set<Int>]()
			for index in built where sizes[loops[index], default: 0] > 1 && loops[index] != loops[position] {
				typesByLoop[loops[index], default: []].insert(bodies[index].type)
			}
			return typesByLoop.values.contains { $0.count > 1 }
		}
	}
}

extension BodySteps.Dependency {
	/// Whether `type` wraps an optional, as `LazilyInstantiated<Service?>` does.
	private static func isWrapperOfOptional(_ type: TypeDescription) -> Bool {
		if case let .simple(_, generics) = type {
			type.asInstantiatedType != type && generics.contains { $0.isOptional }
		} else {
			false
		}
	}

	/// Whether `property` may hold no value: a wrapper of an optional hands on `nil` just as an optional wrapper does.
	static func isOptional(_ property: Property) -> Bool {
		property.typeDescription.isOptional || isWrapperOfOptional(property.typeDescription.unwrapped)
	}

	/// The number of the wrapper that `property` has (`wrapper`).
	static func wrapper(of property: Property) -> Int {
		2 * (Property.PropertyType.allCases.firstIndex(of: property.propertyType) ?? 0) + (isWrapperOfOptional(property.typeDescription.unwrapped) ? 1 : 0)
	}

	fileprivate init(_ dependency: Dependency, names: inout BodySteps.Names) {
		let source: Source = switch dependency.source {
		case let .instantiated(fulfillingType, _): .instantiated(by: fulfillingType.map { names.position(of: Self.typeBuilt(of: $0)) })
		case .received: .received
		case let .aliased(fulfillingProperty, _, _): .renamed(from: names.key(of: fulfillingProperty))
		case .forwarded: .forwarded
		}
		self.init(
			key: names.key(of: dependency.property),
			isOptional: Self.isOptional(dependency.property),
			wrapper: Self.wrapper(of: dependency.property),
			source: source,
		)
	}
}

extension BodySteps.LevelUse {
	fileprivate init(_ use: TypeBody.LevelUse, names: inout BodySteps.Names, answer: BodySteps.Answer, levelOfSibling: (reader: Int, sibling: Int)?) {
		self.answer = answer
		self.levelOfSibling = levelOfSibling
		way = use.way.map(\.position)
		member = use.member?.position
		made = use.made?.parts.map { part in
			part.members.map { member in
				switch member {
				case let .read(way): .read(way.map(\.position))
				case let .made(part, outer): .made(part: part, outer: outer.map { names.position(of: $0.spelling) })
				}
			}
		}
		madeAround = use.levelMadeAround?.keys.map { names.position(of: $0.spelling) }
		levelsHeldInMade = use.levelsHeldInMade
		madeAroundMember = use.levelMadeAroundMember?.keys.map { names.position(of: $0.spelling) }
		levelsHeldByMember = (use.member ?? use.memberOfFillersLevel).map { $0.scopeEnum.cases[$0.position].levelsHeld.count } ?? 0
		fields = use.fields.map(Int.init)
		memberOfFillersLevel = use.memberOfFillersLevel?.position
		let fieldCountOfFiller = use.memberOfFillersLevel.flatMap { $0.scopeEnum.cases[$0.position].values?.fields.count } ?? 0
		isFunction = fieldCountOfFiller > use.valuesOfFunction
		valuesOfFunction = use.valuesOfFunction
		callsWithForwarded = use.callsWithForwarded || use.structOfForwarded != nil
	}
}
