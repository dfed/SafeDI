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

import Foundation

/// A throwaway: one table of what is in reach at each spot of a root's generated code, and what each name means there.
///
/// Every type a root builds is one function at the root's top (a second copy at most, `@Sendable`), and every value or level
/// it reads from above is a parameter. A read is answered once, by `lookup`, for the spot that asks: the nearest binding of
/// the label in a form that provides it, or the body's own row, which each call of the body answers in turn.
enum SharedReachSwitch {
	// safedi-source-rule: allow outsideRead — a throwaway's switch, read once.
	static let isOn = ProcessInfo.processInfo.environment["SAFEDI_SHARED_REACH"] != "0"
	/// Whether the run logs each type whose properties are built in another order than before the shared answer.
	// safedi-source-rule: allow outsideRead — a throwaway's switch, read once.
	static let logsMovedSiblings = ProcessInfo.processInfo.environment["SAFEDI_LOG_MOVED"] != nil
}

/// A shape the throwaway does not write yet, or a read nothing answers.
struct SharedReachRefusal: Error, CustomStringConvertible {
	let description: String
}

final class SharedReach {
	/// A level of a builder: the enum it is of, over what its places build, or over the level of what a fill builds.
	indirect enum LevelRef: Hashable {
		case over(SeamSignature.ScopeEnum.Key, LevelRef?)

		var key: SeamSignature.ScopeEnum.Key {
			switch self {
			case let .over(key, _): key
			}
		}

		var built: LevelRef? {
			switch self {
			case let .over(_, built): built
			}
		}

		/// This level with `further` beneath its innermost.
		func over(_ further: LevelRef) -> LevelRef {
			.over(key, built?.over(further) ?? further)
		}
	}

	enum ReadKey: Hashable {
		/// A value of `property`, whose type is unwrapped: any form of it only if available or as an optional, or it alone.
		case value(Property, acceptsOptional: Bool)
		case level(LevelRef)
	}

	/// What a spot binds a name to.
	struct Binding {
		let expression: String
		let property: Property
		/// The field of a member's values the value stands in, where it stands in the struct the member is handed.
		var field: Int?
		/// The item of the body that binds it, where one does.
		var item: Int?
	}

	struct Row {
		var isRequired = false
		var exists = false
		var mayBeNil = false
		var isLazy = false
		/// Whether a `@Sendable` closure or function captures the value, which a lazy wrapper then has to be `Sendable` for.
		var isCaptured = false
		/// Whether every call that passes the lazy wrapper passes a `Sendable` one.
		var isAlwaysSendable = true
		/// Whether a plain `LazilyInstantiated` the user declares reaches it.
		var isDeclaredLazy = false
		/// Whether the body takes the instance of a lazy wrapper, which its `@Sendable` functions could not capture.
		var isHeldInstance = false
		var name = ""
		/// The item of the root whose value every call of the body would pass, which the body then captures instead.
		var capturedItem: Int?
	}

	/// One thing a type's body binds, in build order.
	struct Item {
		enum Kind {
			case built(Int, isErased: Bool)
			case unavailable
			case hole
			case alias(of: Property, isErased: Bool, onlyIfAvailable: Bool, reference: String?)
		}

		let property: Property
		var kind: Kind
		let loop: Int32
	}

	/// What a member of a level's function returns.
	struct Member {
		enum Kind {
			case fill(Int, SeamSignature.Hole)
			case nothing
			case passedUp
			case level(LevelRef, Int)
		}

		let enumCase: SeamSignature.ScopeEnum.Case
		let use: SeamCarrierValues.Use?
		let kind: Kind
		/// What the type the level describes declares above the places beneath the member and may not hand over there: read
		/// there, it is an error where no value of the member's provides it.
		let declaredAboveFills: [Property]
		/// The places the member stands for, one for each way of the library's tree to it.
		let holes: [SeamSignature.Hole]
	}

	final class Body {
		enum Kind {
			case root
			case type
			case call(SeamCall)
			case level(LevelRef, call: ConstructionScope)
		}

		init(kind: Kind, scope: ConstructionScope, isSendable: Bool, levelFamilies: Set<Bool> = []) {
			self.kind = kind
			self.scope = scope
			self.isSendable = isSendable
			self.levelFamilies = levelFamilies
		}

		let kind: Kind
		let scope: ConstructionScope
		let isSendable: Bool
		/// The families, `@Sendable` or not, of the levels of the body's own type its callers can hand it.
		let levelFamilies: Set<Bool>
		var name = ""
		var forwarded = [Property]()
		var items = [Item]()
		var members = [Member]()
		var levelArguments = [(label: String, key: SeamSignature.ScopeEnum.Key, body: Int?)]()
		var rows = [ReadKey: Row]()
		var rowOrder = [ReadKey]()
		/// The reads this body makes itself, and each call it makes, by the spot that makes it.
		var reads = [(spot: Int, key: ReadKey, isRequired: Bool)]()
		var calls = [(spot: Int, target: Int)]()
		/// The reads a `@Sendable` autoclosure of a call makes, by index.
		var readsInAutoclosure = Set<Int>()
	}

	enum Answer {
		case binding(Binding)
		case maker(Int)
		/// A member of the body's own level: the case, of the level `of`.
		case member(of: LevelRef, SeamSignature.ScopeEnum.Case)
		/// Nothing: a declaration of the label that the body binds later hides those further out.
		case absent
		/// What the library declares above the place it calls the member for, and does not hand over there: it hides every
		/// declaration further out, and reading it is an error (`refuseReadsNotHandedOver`), never `nil`.
		case notHandedOver(Property)
		case above
	}

	private struct BodyKey: Hashable {
		let record: ObjectIdentifier
		let isSendable: Bool
		let level: LevelRef?
		var levelFamilies = Set<Bool>()
	}

	init(world: TypeFactsGraph, seamRoot: ScopeGenerator.SeamRoot?, seam: Instantiable?) throws {
		self.world = world
		self.seamRoot = seamRoot
		self.seam = seam
		for declaration in 0..<DeclarationID(world.declarationCount) {
			let scope = world.scope(of: declaration)
			if world.graph.nodes[Int(declaration)].key.leaf == .none {
				// A type is a node for each property it is built as and for each form of it. A node's children are its record's,
				// which the record alone holds, so every node of a record has the same body: a difference stops the generation.
				let children = children(of: declaration)
				if let earlier = declarationByRecord[ObjectIdentifier(scope.identity)] {
					guard earlier.children == children else {
						throw SharedReachRefusal(description: "two bodies of \(scope.instantiable.concreteInstantiable.asSource): \(earlier.children.map(\.text)) and \(children.map(\.text))")
					}
				} else {
					declarationByRecord[ObjectIdentifier(scope.identity)] = (declaration, children)
				}
			}
			typesDeclaredEscaping.formUnion(scope.typesDeclaredEscaping)
			if let call = scope.seamCall {
				register(call.calledBuilders.scopeEnums)
				calledEnums += call.calledBuilders.scopeEnums
			}
		}
		if let seamRoot {
			ownEnums = seamRoot.signature.scopeEnums
			register(ownEnums)
			for scopeEnum in ownEnums {
				for enumCase in scopeEnum.cases {
					if case let .fill(innerKey, innerType, enumKey, _, _) = enumCase.kind {
						// The place may stand in a seam the called one calls in turn.
						var toVisit = [innerKey]
						while let key = toVisit.popLast() {
							guard insert(Carried(seam: key.seamType, describedType: key.describedType, holeType: key.holeType, isSendable: key.isSendable, fill: enumKey), hasInnerScope: innerType != nil) else { continue }
							toVisit += enumsByKey[key]?.cases.compactMap { SeamSignature.ScopeEnum.heldKey(of: $0) } ?? []
						}
					}
				}
			}
			let declarations = ScopeGenerator.seamRootBodyDeclarations(of: seam!, seamRoot: seamRoot)
			let builderNames = Set(seamRoot.signature.builders.map(\.internalName))
			let calls = seamRoot.autoclosureCallByLabel(of: seam!)
			outer = declarations.outerDeclarations.filter { !builderNames.contains($0.label) }.map { Binding(expression: calls[$0.label] ?? $0.label, property: $0) }
			takenNames.formUnion(declarations.namesInScope)
		}
		carrierValues = SeamCarrierValues.bySeam(of: calledEnums + ownEnums)
		_ = try type(world.scope(of: world.rootDeclaration), isSendable: false, isRoot: true)
		while let next = pending.popLast() {
			try next()
		}
		orderBodies()
		try answerReads()
		captureRootValues()
		nameRows()
	}

	private struct Carried: Hashable {
		let seam: TypeDescription
		let describedType: TypeDescription?
		let holeType: SeamSignature.HoleType
		let isSendable: Bool
		let fill: SeamSignature.ScopeEnum.Key
	}

	private let world: TypeFactsGraph
	private let seamRoot: ScopeGenerator.SeamRoot?
	private let seam: Instantiable?
	private var declarationByRecord = [ObjectIdentifier: (declaration: DeclarationID, children: [Child])]()
	fileprivate var typesDeclaredEscaping = Set<TypeDescription>()
	private var enumsByKey = [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]()
	private var spelledBuiltTypes = [TypeDescription: TypeDescription]()
	/// The structs of values a body's constants are handed, each bound once and handed on in the next.
	private var structNames = [String: String]()
	private var structLines = [String]()
	private var bindsStructs = false
	private var minimumBoundStructEnd = 0
	private var ownEnums = [SeamSignature.ScopeEnum]()
	private var calledEnums = [SeamSignature.ScopeEnum]()
	private var carried = Set<Carried>()
	/// The levels a fill's own type reads that the caller of the called seam hands it apart, not in the seam's level.
	private var carriedApart = Set<Carried>()
	private var carrierValues = [TypeDescription: SeamCarrierValues]()
	private var outer = [Binding]()
	private(set) var bodies = [Body]()
	private var bodyByKey = [BodyKey: Int]()
	private var pending = [() throws -> Void]()
	private var takenNames = Set<String>()
	private var nextSuffixByName = [String: Int]()

	private func insert(_ value: Carried, hasInnerScope: Bool) -> Bool {
		hasInnerScope ? carried.insert(value).inserted : carriedApart.insert(value).inserted
	}

	private func register(_ scopeEnums: [SeamSignature.ScopeEnum]) {
		for scopeEnum in scopeEnums where enumsByKey[scopeEnum.key] == nil {
			enumsByKey[scopeEnum.key] = scopeEnum
			// A key spells its type without `any`, which the text needs.
			for enumCase in scopeEnum.cases {
				if case let .place(sites) = enumCase.kind {
					for site in sites {
						guard let built = site.path.last?.typeDescription.builtTypeOfWrapper else { continue }
						if (spelledBuiltTypes[built.spelledCanonically]?.asSource.count ?? 0) < built.asSource.count {
							spelledBuiltTypes[built.spelledCanonically] = built
						}
					}
				}
			}
		}
	}

	// MARK: Bodies

	/// What a body binds for one edge of a node: all `buildType` reads of it.
	private struct Child: Equatable {
		let record: ObjectIdentifier
		let property: Property?
		let isErased: Bool
		let isFill: Bool
		let leaf: String
		let alias: Property?
		let isOnlyIfAvailable: Bool
		let isUnavailable: Bool
		/// The loop of builders the edge is of, by the position of the loop's first edge.
		let loop: Int?

		var text: String {
			"\(property?.asSource ?? "-") \(leaf) \(isErased) \(isFill) \(isUnavailable) \(loop ?? -1) \(record)"
		}
	}

	/// The children of `declaration` in build order.
	private func children(of declaration: DeclarationID) -> [Child] {
		let edges = Array(world.edges(from: declaration))
		let facts = Array(world.edgeFacts(from: declaration))
		var firstOfLoop = [Int32: Int]()
		return edges.indices.sorted { (facts[$0].buildPosition, $0) < (facts[$1].buildPosition, $1) }.enumerated().map { position, edge in
			let node = world.graph.nodes[Int(edges[edge])]
			let loop = facts[edge].loop
			if loop >= 0, firstOfLoop[loop] == nil {
				firstOfLoop[loop] = position
			}
			return Child(record: ObjectIdentifier(node.scope.identity), property: node.property, isErased: node.key.erasedToConcreteExistential, isFill: node.key.isFill, leaf: "\(node.key.leaf)", alias: node.alias?.fulfillingProperty, isOnlyIfAvailable: node.isOnlyIfAvailableAlias, isUnavailable: node.scope.isUnavailableDependency, loop: firstOfLoop[loop])
		}
	}

	private func uniqueName(_ name: String) -> String {
		var unique = name
		var suffix = nextSuffixByName[name] ?? 2
		while !takenNames.insert(unique).inserted {
			unique = "\(name)_\(suffix)".spelledAsJoinedIdentifier
			suffix += 1
		}
		// The next one of the name starts where this one ended, or an app of functions of one name takes the square of their number.
		nextSuffixByName[name] = suffix
		return unique
	}

	/// Numbers the bodies in the order a walk from the root first reaches them, and names them in it: they are made from a
	/// list of open work, never one inside the other, since a tree can be as deep as an app has types.
	private func orderBodies() {
		var order = [Int]()
		var position = [Int?](repeating: nil, count: bodies.count)
		var toVisit = [(index: 0, label: String?.none)]
		while let (index, label) = toVisit.popLast() {
			guard position[index] == nil else { continue }
			position[index] = order.count
			order.append(index)
			let body = bodies[index]
			if let label {
				body.name = ScopeGenerator.functionName(toBuildPropertyNamed: label)
			}
			toVisit += body.calls.reversed().map { spot, target in
				// A function is named after the property it is first reached at, and a level's after the level.
				if body.members.indices.contains(spot), case let .fill(_, hole) = body.members[spot].kind {
					(target, hole.property.label)
				} else if body.items.indices.contains(spot), case .built = body.items[spot].kind {
					(target, body.items[spot].property.label)
				} else {
					(target, nil)
				}
			}
		}
		func moved(_ index: Int) -> Int {
			position[index] ?? index
		}
		bodies = order.map { bodies[$0] }
		for body in bodies {
			body.calls = body.calls.map { ($0.spot, moved($0.target)) }
			body.levelArguments = body.levelArguments.map { ($0.label, $0.key, $0.body.map(moved)) }
			for spot in body.items.indices {
				if case let .built(target, isErased) = body.items[spot].kind {
					body.items[spot].kind = .built(moved(target), isErased: isErased)
				}
			}
			body.members = body.members.map { member in
				let kind: Member.Kind = switch member.kind {
				case let .fill(target, hole): .fill(moved(target), hole)
				case let .level(level, target): .level(level, moved(target))
				case .nothing: .nothing
				case .passedUp: .passedUp
				}
				return Member(enumCase: member.enumCase, use: member.use, kind: kind, declaredAboveFills: member.declaredAboveFills, holes: member.holes)
			}
			if case .root = body.kind {
				continue
			}
			body.name = uniqueName(body.name)
		}
	}

	private func type(_ scope: ConstructionScope, isSendable: Bool, isRoot: Bool = false, levelFamilies: Set<Bool> = []) throws -> Int {
		let key = BodyKey(record: ObjectIdentifier(scope.identity), isSendable: isSendable, level: nil, levelFamilies: levelFamilies)
		if let index = bodyByKey[key] {
			return index
		}
		let index = bodies.count
		bodyByKey[key] = index
		let body = Body(kind: isRoot ? .root : scope.seamCall.map(Body.Kind.call) ?? .type, scope: scope, isSendable: isSendable, levelFamilies: levelFamilies)
		bodies.append(body)
		if !isRoot {
			body.forwarded = scope.instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property)
		}
		pending.append {
			if let call = scope.seamCall, !isRoot {
				try self.buildCall(body, call: call)
			} else {
				try self.buildType(body)
			}
		}
		return index
	}

	private func buildType(_ body: Body) throws {
		let scope = body.scope
		guard let declaration = declarationByRecord[ObjectIdentifier(scope.identity)]?.declaration else {
			throw SharedReachRefusal(description: "no declaration of \(scope.instantiable.concreteInstantiable.asSource)")
		}
		let edges = Array(world.edges(from: declaration))
		let facts = Array(world.edgeFacts(from: declaration))
		var references = [Property: String]()
		for case let .aliased(property, _, _, _, reference) in scope.propertiesToGenerate {
			references[property] = reference
		}
		var bound = Set<Property>()
		var loops = [Int32]()
		var ordered = [(edge: Int, loop: Int32)]()
		for edge in edges.indices.sorted(by: { (facts[$0].buildPosition, $0) < (facts[$1].buildPosition, $1) }) {
			ordered.append((edge, facts[edge].loop))
			if facts[edge].loop >= 0, !loops.contains(facts[edge].loop) {
				loops.append(facts[edge].loop)
			}
		}
		for (edge, loop) in ordered {
			let node = world.graph.nodes[Int(edges[edge])]
			guard !node.key.isFill, let property = node.property, bound.insert(property).inserted else { continue }
			let isErased = node.key.erasedToConcreteExistential
			let spot = body.items.count
			switch node.key.leaf {
			case .hole:
				let level = ownLevel(of: body, at: property, isSendable: body.isSendable) { enumCase, _ in
					if case let .place(sites) = enumCase.kind {
						sites.contains { $0.path.last == property }
					} else {
						false
					}
				}
				guard let level else {
					if property.typeDescription.isOptional {
						body.items.append(Item(property: property, kind: .unavailable, loop: -1))
						continue
					}
					throw SharedReachRefusal(description: "no case for hole \(property.asSource) of \(scope.instantiable.concreteInstantiable.asSource) \(body.isSendable) among \(describeEnums())")
				}
				body.items.append(Item(property: property, kind: .hole, loop: loop))
				body.reads.append((spot, .level(level.0), true))
				addFieldReads(of: level.1, in: body, at: spot)
			case .alias:
				guard let fulfilling = node.alias?.fulfillingProperty else { continue }
				body.items.append(Item(property: property, kind: .alias(of: fulfilling, isErased: isErased, onlyIfAvailable: node.isOnlyIfAvailableAlias, reference: references[property]), loop: loop))
				body.reads.append((spot, key(reading: fulfilling, onlyIfAvailable: node.isOnlyIfAvailableAlias), !node.isOnlyIfAvailableAlias))
			case .none:
				if node.scope.isUnavailableDependency {
					body.items.append(Item(property: property, kind: .unavailable, loop: -1))
				} else {
					let target = try type(node.scope, isSendable: body.isSendable || property.propertyType.isSendable, levelFamilies: levelFamilies(of: node.scope, at: property, in: body))
					body.items.append(Item(property: property, kind: .built(target, isErased: isErased), loop: loop))
					body.calls.append((spot, target))
				}
			}
		}
		guard case .type = body.kind else { return }
		try addConstructionReads(of: body)
	}

	private func addConstructionReads(of body: Body) throws {
		let instantiable = body.scope.instantiable
		guard let initializer = instantiable.initializer else { return }
		var autoclosures = Set<String>()
		if case let .call(call) = body.kind {
			autoclosures.formUnion(call.parameters.filter { $0.deferral == .deferred(isSendable: true) }.map(\.property.label))
		}
		for (_, dependency) in try initializer.createInitializerArguments(given: instantiable.dependencies) {
			if case let .received(onlyIfAvailable) = dependency.source {
				if autoclosures.contains(dependency.property.label) {
					body.readsInAutoclosure.insert(body.reads.count)
				}
				body.reads.append((body.items.count, key(reading: dependency.property, onlyIfAvailable: onlyIfAvailable), !onlyIfAvailable))
			}
		}
	}

	private func addFieldReads(of enumCase: SeamSignature.ScopeEnum.Case, in body: Body, at spot: Int) {
		for field in enumCase.values?.fields ?? [] {
			body.reads.append((spot, key(reading: field.property, onlyIfAvailable: field.isReceivedOnlyIfAvailable), !field.isReceivedOnlyIfAvailable))
		}
	}

	private func key(reading property: Property, onlyIfAvailable: Bool) -> ReadKey {
		.value(property.asUnwrappedProperty, acceptsOptional: onlyIfAvailable || property.typeDescription.isOptional)
	}

	private func isEnum(_ scopeEnum: SeamSignature.ScopeEnum, ofBody body: Body) -> Bool {
		// A signature lists the levels of the seams its tree calls too: a type in this tree is read through this seam's.
		if scopeEnum.key.seamType != seam?.concreteInstantiable {
			false
		} else if case .root = body.kind {
			scopeEnum.key.describedType == nil
		} else {
			scopeEnum.key.describedType == body.scope.instantiable.concreteInstantiable
		}
	}

	/// The families of the levels of `scope`'s type the levels `body` holds lead to at `property`.
	private func levelFamilies(of scope: ConstructionScope, at property: Property, in body: Body) -> Set<Bool> {
		let label = property.label.spelledWithoutBackticks
		var families = Set<Bool>()
		for scopeEnum in ownEnums where isEnum(scopeEnum, ofBody: body) && (body.levelFamilies.isEmpty || body.levelFamilies.contains(scopeEnum.key.isSendable)) {
			for enumCase in scopeEnum.cases {
				let name = enumCase.name.spelledWithoutBackticks
				if name == label || name.hasPrefix(label + "_"), case let .nested(held, _, _) = enumCase.kind, held.describedType == scope.instantiable.concreteInstantiable {
					families.insert(held.isSendable)
				}
			}
		}
		return families
	}

	/// The level of the body's own type whose case at `property` `matches`, and the case.
	private func ownLevel(of body: Body, at property: Property, isSendable: Bool, matching matches: (SeamSignature.ScopeEnum.Case, LevelRef) -> Bool) -> (LevelRef, SeamSignature.ScopeEnum.Case)? {
		let label = property.label.spelledWithoutBackticks
		var prefixed: (LevelRef, SeamSignature.ScopeEnum.Case)?
		// A seam declares one level of a type where both copies of it read the same places, `@Sendable` if either is.
		// One of a family no caller holds is handed to nobody.
		let declared = ownEnums.filter { isEnum($0, ofBody: body) }
		let handed = declared.filter { body.levelFamilies.contains($0.key.isSendable) }
		let candidates = handed.isEmpty ? declared : handed
		for scopeEnum in candidates.filter({ $0.key.isSendable == isSendable }) + candidates.filter({ $0.key.isSendable != isSendable }) {
			let level = LevelRef.over(scopeEnum.key, nil)
			for enumCase in scopeEnum.cases where matches(enumCase, level) {
				let name = enumCase.name.spelledWithoutBackticks
				if name == label {
					return (level, enumCase)
				}
				if name.hasPrefix(label + "_"), prefixed == nil {
					prefixed = (level, enumCase)
				}
			}
		}
		return prefixed
	}

	/// The level `enumCase`, a case of `level`, holds.
	private func held(by enumCase: SeamSignature.ScopeEnum.Case, of level: LevelRef) -> LevelRef? {
		switch enumCase.kind {
		case .place: level.built
		case let .nested(key, _, _), let .inner(key, _, _): .over(key, level.built)
		case let .fill(innerKey, _?, key, _, _): .over(innerKey, .over(key, level.built))
		case let .fill(_, nil, key, _, _): .over(key, level.built)
		}
	}

	private func buildCall(_ body: Body, call: SeamCall) throws {
		try addConstructionReads(of: body)
		let calledBuilders = call.calledBuilders
		var fills = [String: SeamSignature.Hole]()
		var holes = [String: [SeamSignature.Hole]]()
		var scopes = [String: ConstructionScope]()
		var passedUp = Set<String>()
		for argument in body.scope.holeArguments {
			switch argument {
			case let .fill(hole, scope, _):
				fills[ScopeGenerator.fillCaseKey(of: hole)] = hole
				holes[ScopeGenerator.fillCaseKey(of: hole), default: []].append(hole)
				scopes[ScopeGenerator.fillCaseKey(of: hole)] = scope
			case let .passUp(hole):
				passedUp.insert(ScopeGenerator.fillCaseKey(of: hole))
			}
		}
		let arguments = CallArguments(fills: fills, holes: holes, scopes: scopes, passedUp: passedUp, levels: calledBuilders.builders.flatMap { reachedLevels(from: $0.enumKey) })
		for builder in calledBuilders.builders {
			let keys = reachedCaseKeys(from: builder.enumKey)
			if keys.contains(where: { fills[$0] != nil }) {
				let index = try level(.over(builder.enumKey, nil), of: body, isFormedInSendable: body.isSendable, arguments: arguments)
				body.levelArguments.append((builder.generatedOnlyArgumentLabel, builder.enumKey, index))
				body.calls.append((0, index))
			} else if keys.contains(where: passedUp.contains), seamRoot != nil {
				body.levelArguments.append((builder.generatedOnlyArgumentLabel, builder.enumKey, nil))
				body.reads.append((0, .level(.over(builder.enumKey, nil)), true))
			} else if builder.enumKey.holeType.builtType.isOptional {
				let index = try level(.over(builder.enumKey, nil), of: body, isFormedInSendable: body.isSendable, arguments: CallArguments(fills: [:], holes: [:], scopes: [:], passedUp: []))
				body.levelArguments.append((builder.generatedOnlyArgumentLabel, builder.enumKey, index))
				body.calls.append((0, index))
			} else {
				throw SharedReachRefusal(description: "builder \(builder.label) of \(body.scope.instantiable.concreteInstantiable.asSource) neither filled nor passed up")
			}
		}
	}

	private struct CallArguments {
		let fills: [String: SeamSignature.Hole]
		/// The places each case stands for: one for each way of the library's tree to it.
		let holes: [String: [SeamSignature.Hole]]
		let scopes: [String: ConstructionScope]
		let passedUp: Set<String>
		/// Every level the call's builders reach.
		var levels = [SeamSignature.ScopeEnum]()
	}

	private func caseKey(_ scopeEnum: SeamSignature.ScopeEnum, _ enumCase: SeamSignature.ScopeEnum.Case) -> String {
		let enumType: TypeDescription = if let root = scopeEnum.rootTypeName {
			.nested(name: scopeEnum.typeName, parentType: .simple(name: root, generics: []), generics: [])
		} else {
			.simple(name: scopeEnum.typeName, generics: [])
		}
		return "\(scopeEnum.key.seamType.asSource) \(enumType.asSource) \(enumCase.name)"
	}

	private func reachedLevels(from key: SeamSignature.ScopeEnum.Key) -> [SeamSignature.ScopeEnum] {
		var visited = Set<SeamSignature.ScopeEnum.Key>()
		var toVisit = [key]
		var levels = [SeamSignature.ScopeEnum]()
		while let key = toVisit.popLast() {
			guard visited.insert(key).inserted, let scopeEnum = enumsByKey[key] else { continue }
			levels.append(scopeEnum)
			for enumCase in scopeEnum.cases {
				if case let .fill(innerKey, _, _, _, _) = enumCase.kind {
					toVisit.append(innerKey)
				}
				if let held = SeamSignature.ScopeEnum.heldKey(of: enumCase) {
					toVisit.append(held)
				}
			}
		}
		return levels
	}

	/// The keys of the cases of places the level of `key` reaches.
	private func reachedCaseKeys(from key: SeamSignature.ScopeEnum.Key) -> [String] {
		var visited = Set<SeamSignature.ScopeEnum.Key>()
		var toVisit = [key]
		var keys = [String]()
		while let key = toVisit.popLast() {
			guard visited.insert(key).inserted, let scopeEnum = enumsByKey[key] else { continue }
			for enumCase in scopeEnum.cases {
				if case .place = enumCase.kind {
					keys.append(caseKey(scopeEnum, enumCase))
				}
				if let held = SeamSignature.ScopeEnum.heldKey(of: enumCase) {
					toVisit.append(held)
				}
			}
		}
		return keys
	}

	/// The function that forms the level `level` of `call`'s builder, whose members build what the call fills.
	private func level(_ level: LevelRef, of call: Body, isFormedInSendable: Bool, arguments: CallArguments) throws -> Int {
		let isSendable = isFormedInSendable || level.key.isSendable
		// A level no fill or place is beneath is `nil` throughout, whoever calls: one function for the root.
		let isAbsent = !reachedCaseKeys(from: level.key).contains { arguments.fills[$0] != nil || arguments.passedUp.contains($0) } && !(level.built.map { reachedCaseKeys(from: $0.key).contains { arguments.fills[$0] != nil || arguments.passedUp.contains($0) } } ?? false)
		let key = BodyKey(record: isAbsent ? ObjectIdentifier(self) : ObjectIdentifier(call.scope.identity), isSendable: isSendable, level: level)
		if let index = bodyByKey[key] {
			return index
		}
		guard let scopeEnum = enumsByKey[level.key] else { throw SharedReachRefusal(description: "no enum of \(level.key.seamType.asSource)") }
		let index = bodies.count
		bodyByKey[key] = index
		let body = Body(kind: .level(level, call: call.scope), scope: call.scope, isSendable: isSendable)
		bodies.append(body)
		let carrierName = ReservedName.seamCarrier(ofEnum: scopeEnum.type)?.name ?? scopeEnum.typeName
		body.name = "\(carrierName)_\(level.key.seamType.asIdentifier)".spelledAsJoinedIdentifier
		pending.append {
			try self.buildLevel(body, level, scopeEnum, of: call, isSendable: isSendable, arguments: arguments)
		}
		return index
	}

	private func buildLevel(_ body: Body, _ level: LevelRef, _ scopeEnum: SeamSignature.ScopeEnum, of call: Body, isSendable: Bool, arguments: CallArguments) throws {
		let values = carrierValues[scopeEnum.key.seamType]
		let levelName = SeamCarrierValues.level(ofEnum: scopeEnum.type)
		for (spot, enumCase) in scopeEnum.cases.enumerated() {
			let use = levelName.map { (values ?? SeamCarrierValues()).use(ofLevel: $0, count: enumCase.values?.fields.count ?? 0) }
			let kind: Member.Kind
			switch enumCase.kind {
			case .place:
				let place = caseKey(scopeEnum, enumCase)
				if let built = level.built {
					// The place of a seam a fill's tree calls: what stands there is the level of the fill's own type.
					let target = try self.level(built, of: call, isFormedInSendable: isSendable, arguments: arguments)
					body.calls.append((spot, target))
					kind = .level(built, target)
				} else if let hole = arguments.fills[place], let scope = arguments.scopes[place] {
					if scope.isUnavailableDependency {
						kind = .nothing
					} else {
						let target = try type(scope, isSendable: isSendable || hole.property.propertyType.isSendable, levelFamilies: Set(carried.union(carriedApart).filter { $0.seam == level.key.seamType && $0.describedType == level.key.describedType && $0.holeType == level.key.holeType && $0.isSendable == level.key.isSendable && $0.fill.describedType == scope.instantiable.concreteInstantiable }.map(\.fill.isSendable)))
						body.calls.append((spot, target))
						kind = .fill(target, hole)
					}
				} else if arguments.passedUp.contains(place), seamRoot != nil {
					kind = .passedUp
					body.reads.append((spot, .level(level), true))
				} else {
					kind = .nothing
				}
			case let .nested(heldKey, _, _),
			     let .inner(heldKey, _, _):
				let held = LevelRef.over(heldKey, level.built)
				let target = try self.level(held, of: call, isFormedInSendable: isSendable, arguments: arguments)
				body.calls.append((spot, target))
				kind = .level(held, target)
			case let .fill(innerKey, innerEnumType, heldKey, _, _):
				guard innerEnumType != nil else {
					let held = LevelRef.over(heldKey, level.built)
					let target = try self.level(held, of: call, isFormedInSendable: isSendable, arguments: arguments)
					body.calls.append((spot, target))
					kind = .level(held, target)
					break
				}
				let held = LevelRef.over(innerKey, .over(heldKey, level.built))
				let target = try self.level(held, of: call, isFormedInSendable: isSendable, arguments: arguments)
				body.calls.append((spot, target))
				kind = .level(held, target)
			}
			body.members.append(Member(enumCase: enumCase, use: use, kind: kind, declaredAboveFills: declaredAboveFills(by: enumCase, of: level, arguments: arguments), holes: arguments.holes[caseKey(scopeEnum, enumCase)] ?? []))
		}
	}

	// MARK: Lookup

	private func provides(_ declared: Property, _ read: Property, acceptsOptional: Bool) -> Bool {
		guard declared.label == read.label else { return false }
		if declared.typeDescription == read.typeDescription {
			return true
		}
		if acceptsOptional, declared.asUnwrappedProperty.typeDescription == read.typeDescription {
			return true
		}
		guard !declared.typeDescription.isOptional, let instance = declared.typeDescription.lazilyInstantiatedInstanceType else { return false }
		return instance == read.typeDescription || acceptsOptional && instance.unwrapped == read.typeDescription
	}

	/// Whether no type of the root's tree, and no library as far as it says, declares `read` in the form it is read in. A
	/// library that is generated for callers it doesn't know can't tell.
	private func isDeclaredNowhere(_ read: Property) -> Bool {
		guard seamRoot == nil else { return false }
		let declared = declaredWrappers ?? {
			var declared = Set<Property>()
			func insert(_ property: Property) {
				if property.asUnwrappedProperty.propertyType.isLazilyInstantiated {
					declared.insert(property.asUnwrappedProperty)
				}
			}
			for declaration in 0..<DeclarationID(world.declarationCount) {
				let scope = world.scope(of: declaration)
				for dependency in scope.instantiable.dependencies {
					switch dependency.source {
					case .received: break
					case .aliased,
					     .forwarded,
					     .instantiated: insert(dependency.property)
					}
				}
				for argument in scope.holeArguments {
					let hole = switch argument {
					case let .fill(hole, _, _),
					     let .passUp(hole): hole
					}
					hole.fields.map(\.property).forEach(insert)
					declaredAbove(hole).map(\.property).forEach(insert)
				}
			}
			for scopeEnum in calledEnums {
				for field in scopeEnum.cases.flatMap({ $0.values?.fields ?? [] }) {
					insert(field.property)
				}
			}
			return declared
		}()
		declaredWrappers = declared
		return !declared.contains(read)
	}

	private var declaredWrappers: Set<Property>?

	/// The one lookup: what `key` means at `spot` of `body`.
	func lookup(_ key: ReadKey, at spot: Int, in body: Body, isRequired: Bool) -> Answer {
		switch key {
		case let .value(read, acceptsOptional):
			switch body.kind {
			case .level:
				guard body.members.indices.contains(spot) else { return .above }
				let member = body.members[spot]
				let fields = member.enumCase.values?.fields ?? []
				if case .fill = member.kind, let declared = member.holes.flatMap(\.cycleReentryDeclarations).first(where: { provides($0.property, read, acceptsOptional: acceptsOptional) }) {
					// A loop of the library declares it again: whatever the member hands, or stands further out, is the first round's.
					return .notHandedOver(declared.property)
				}
				for (index, field) in fields.enumerated().reversed() {
					let property = field.memoType.map { Property(label: field.property.label, typeDescription: $0) } ?? field.property
					if !isRequired, field.memoType != nil, field.seamParameterOrigin != nil, read.propertyType.isLazilyInstantiated, isDeclaredNowhere(read) {
						// The library's own wrapper around a value it was handed is no declaration of the wrapper.
						continue
					}
					if provides(property, read, acceptsOptional: acceptsOptional) {
						let isInStruct = member.use.map { index < ($0.structEnd ?? 0) } ?? true
						if isInStruct, case let .level(level, call) = body.kind, !isReadable(field, ofSeam: level.key.seamType, calledBy: call) {
							// The library's struct holds it for itself alone: it hands nothing over, and hides what is further out.
							return .notHandedOver(property)
						}
						return .binding(Binding(expression: isInStruct ? capturedFields?[index]?.name ?? fieldPath(index, of: member) : fieldPath(index, of: member), property: property, field: isInStruct ? index : nil))
					}
				}
				if isRequired, !acceptsOptional, let held = fields.last(where: { $0.seamParameterOrigin == nil && !$0.isBoundByPublicMockRoot && $0.memoType == nil && $0.property.typeDescription.isOptional && $0.property.asUnwrappedProperty == read }) {
					// The library holds it there only as an optional: what stands further out needn't be the same value.
					return .notHandedOver(held.property)
				}
				if case .fill = member.kind, !isRequired, let building = member.holes.flatMap(\.sitePath).first(where: { provides($0, read, acceptsOptional: acceptsOptional) }), !building.propertyType.isAnyInstantiator, case let naming = member.holes.filter({ $0.uncarriedDeclarations.contains { $0.property == building } }), !naming.isEmpty, naming.allSatisfy({ $0.sitePath.contains(building) }) {
					// A value that is itself being built there is nothing yet, as in one module.
					return .absent
				}
				if let declared = member.declaredAboveFills.first(where: { provides($0, read, acceptsOptional: acceptsOptional) }) {
					return .notHandedOver(declared)
				}
				return .above
			case .root, .type, .call:
				for (index, item) in body.items.enumerated() where provides(item.property, read, acceptsOptional: acceptsOptional) {
					if spot < body.items.count, item.loop >= 0, body.items[spot].loop == item.loop {
						return .maker(index)
					} else if index < spot {
						return .binding(Binding(expression: item.property.label, property: item.property, item: index))
					} else {
						if index == spot, case .alias = item.kind {
							break
						}
						// The nearest declaration is still being built: a read never goes on to one further out.
						return isRequired ? .notHandedOver(item.property) : .absent
					}
				}
				for property in body.forwarded where provides(property, read, acceptsOptional: acceptsOptional) {
					return .binding(Binding(expression: property.label, property: property))
				}
				if case .root = body.kind {
					for binding in outer where provides(binding.property, read, acceptsOptional: acceptsOptional) {
						return .binding(binding)
					}
				}
				return .above
			}
		case let .level(level):
			if case let .level(own, _) = body.kind {
				guard body.members.indices.contains(spot) else { return .above }
				if case .passedUp = body.members[spot].kind, level == own {
					return .above
				}
				// The level a fill's own type reads, which the called seam's level carries.
				let enumCase = body.members[spot].enumCase
				if case .place = enumCase.kind, own.built == nil, carried.contains(Carried(seam: own.key.seamType, describedType: own.key.describedType, holeType: own.key.holeType, isSendable: own.key.isSendable, fill: level.key)) {
					return .member(of: .over(own.key, level), enumCase)
				}
				// The member's own level over a further one the caller was handed: what the member returns, or what stands at a
				// place of it, is the level asked for.
				var further = level.built
				while let built = further {
					let handed = own.over(built)
					if held(by: enumCase, of: handed) == level {
						return .member(of: handed, enumCase)
					}
					further = built.built
				}
				return .above
			}
			guard spot < body.items.count else { return .above }
			let property = body.items[spot].property
			let isSendable = body.isSendable || property.propertyType.isSendable
			if let own = ownLevel(of: body, at: property, isSendable: isSendable, matching: { enumCase, own in self.held(by: enumCase, of: own) == level }) {
				return isHandedApart(own.0, own.1) ? .above : .member(of: own.0, own.1)
			}
			// What a type whose own level some caller has not takes instead: the member of that level, read where it is held.
			for apart in levelsHandedApart where ownLevel(of: body, at: property, isSendable: isSendable, matching: { enumCase, own in self.held(by: enumCase, of: own) == apart }) != nil {
				let cases = (enumsByKey[apart.key]?.cases ?? []).filter { isHandedApart(apart, $0) && held(by: $0, of: apart) == level }
				if cases.count == 1 {
					return .member(of: apart, cases[0])
				}
			}
			return .above
		}
	}

	/// The levels of types of this tree that some caller of the type does not hold, though it holds what stands beneath
	/// them: a loop closes on the type past its level. The type takes what the level's members return in its place.
	private var levelsHandedApart = [LevelRef]()

	private func isHandedApart(_ level: LevelRef, _ enumCase: SeamSignature.ScopeEnum.Case) -> Bool {
		levelsHandedApart.contains(level) && (enumCase.values?.fields ?? []).isEmpty
	}

	/// Whether `level` is another type's, reached through the member of the body's own level at `spot`.
	private func isReachedThroughMember(_ level: LevelRef, at spot: Int, in body: Body) -> (LevelRef, SeamSignature.ScopeEnum.Case)? {
		guard levelsHandedApart.contains(level), case let .member(holder, enumCase) = lookup(.level(level), at: spot, in: body, isRequired: true), holder != level else { return nil }
		return (holder, enumCase)
	}

	/// Whether this module can read `field` of the values struct `seam` declares.
	private func isReadable(_ field: SeamSignature.Hole.Field, ofSeam seam: TypeDescription, calledBy call: ConstructionScope) -> Bool {
		guard field.access < .public else { return true }
		let root = world.scope(of: world.rootDeclaration).instantiable
		var module: ModuleIdentity?
		for argument in call.holeArguments where module == nil {
			switch argument {
			case let .fill(hole, _, _) where hole.scopeSeamType == seam: module = hole.scopeSeamModule
			case let .passUp(hole) where hole.scopeSeamType == seam: module = hole.scopeSeamModule
			case .fill, .passUp: break
			}
		}
		guard let module else { return true }
		return field.access.satisfies(AccessLevel.required(toConstructFrom: ModuleIdentity(moduleName: root.moduleName, packageName: root.packageName), declaredIn: module, isOwnFile: false))
	}

	private func isRootLevel(_ level: LevelRef, of body: Body) -> SeamSignature.Builder? {
		guard case .root = body.kind, level.built == nil else { return nil }
		return seamRoot?.signature.builders.first { $0.enumKey == level.key }
	}

	/// What a library declares above a place a call fills, and may not hand over there.
	private struct DeclaredAbove {
		let property: Property
		let declaringType: TypeDescription
		/// The library whose level describes the declaring type, where the signature says which.
		var seam: TypeDescription?
		/// Whether the place is where it is missing, whatever the levels above it carry.
		var isJudgedAtPlace = false
		/// Whether the signature names it among the place's values, which a level on the way hands over or drops.
		var isPlacesValue = false

		func isDeclared(by scopeEnum: SeamSignature.ScopeEnum) -> Bool {
			// A library's own first level is that library's, whichever library passes its places up.
			(scopeEnum.key.describedType ?? scopeEnum.key.seamType) == declaringType && (seam == nil || seam == scopeEnum.key.seamType || scopeEnum.key.describedType == nil)
		}
	}

	private func declaredAbove(_ hole: SeamSignature.Hole) -> [DeclaredAbove] {
		hole.uncarriedDeclarations.filter { !$0.isBoundFromCallersArgument }.map { DeclaredAbove(property: $0.property, declaringType: $0.declaringType, seam: $0.passingUpSeam, isJudgedAtPlace: $0.passingUpSeam == nil) }
			+ hole.reenteringCallDeclarations.map { DeclaredAbove(property: $0.property, declaringType: $0.declaringType) }
			+ hole.reenteringPlaceFields.map { DeclaredAbove(property: $0.carried.field.property, declaringType: $0.carried.field.declaringType) }
			+ hole.declarationsHiddenByFields.map { DeclaredAbove(property: $0.property, declaringType: $0.declaringType) }
			+ hole.fields.filter { $0.seamParameterOrigin == nil && !$0.isBoundByPublicMockRoot }.map { DeclaredAbove(property: $0.property, declaringType: $0.declaringType, isPlacesValue: true) }
	}

	/// What the places beneath `enumCase` name as declared above them and not carried by their own values: at the level of
	/// the type that declares it, whose values may carry it, or at the place, where no level on the way is that type's.
	private func declaredAboveFills(by enumCase: SeamSignature.ScopeEnum.Case, of level: LevelRef, arguments: CallArguments) -> [Property] {
		guard let scopeEnum = enumsByKey[level.key] else { return [] }
		if case .place = enumCase.kind, level.built == nil {
			return (arguments.holes[caseKey(scopeEnum, enumCase)] ?? []).flatMap(declaredAbove).filter { declared in
				declared.isJudgedAtPlace || !arguments.levels.contains(where: declared.isDeclared) && !(declared.isPlacesValue && arguments.levels.contains { level in level.cases.contains { $0.values?.fields.contains { $0.property == declared.property } == true } })
			}.map(\.property)
		}
		var further = held(by: enumCase, of: level)
		var keys = [String]()
		while let held = further {
			keys += reachedCaseKeys(from: held.key)
			further = held.built
		}
		return keys.flatMap { arguments.holes[$0] ?? [] }.flatMap(declaredAbove).filter { !$0.isJudgedAtPlace && $0.isDeclared(by: scopeEnum) }.map(\.property)
	}

	/// The reads that found what a library declares and does not hand over, by the member they reached.
	private var readsNotHandedOver = [(property: Property, body: Body)]()

	/// SafeDI's own error for what a fill reads and nothing hands it, the fill judge's (`FillFindingsFromFacts`), or, where
	/// the judge finds none, `description`.
	private func refusal(_ description: String) -> any Error {
		let root = world.scope(of: world.rootDeclaration).instantiable
		if case let .findings(findings, _) = FillFindingsFromFacts.answer(in: world, callerModule: ModuleIdentity(moduleName: root.moduleName, packageName: root.packageName), compilesGeneratedMocks: true), !findings.isEmpty {
			return DependencyTreeGenerator.DependencyTreeGeneratorError.fillFindings(findings)
		}
		var callPlaces = WorldCaptureFold.CallPlaces()
		let captures = WorldCaptureFold.captures(in: world, rootDeclarations: [:], mockBoundProperties: nil, callPlaces: &callPlaces)
		if !captures.isEmpty {
			return DependencyTreeGenerator.DependencyTreeGeneratorError.nonSendableWrapperCapturedBySendableBuilder(captures)
		}
		return SharedReachRefusal(description: description)
	}

	private func refuseReadsNotHandedOver() throws {
		guard let (property, body) = readsNotHandedOver.first else { return }
		throw refusal("`\(property.asSource)`, which `\(body.scope.instantiable.concreteInstantiable.asSource)`’s tree declares, is received beneath a place of that tree that is not handed it.")
	}

	/// A value a `LazilyInstantiated` holds is not handed into a `@Sendable` function: the wrapper cannot go there, and its
	/// instance would be made before anything reads it.
	private func refuseCapturedLazyValues() throws {
		func refuse(_ property: Property, in body: Body) throws {
			throw refusal("`\(property.asSource)` is received inside a `@Sendable` function of `\(body.scope.instantiable.concreteInstantiable.asSource)`’s tree from a `LazilyInstantiated`, which is not `Sendable`.")
		}
		for body in bodies {
			for (position, (spot, key, isRequired)) in body.reads.enumerated() where body.readsInAutoclosure.contains(position) {
				// The library takes it in a `@Sendable` closure, which cannot capture the wrapper either.
				guard case let .value(property, _) = key, source(of: key, at: spot, in: body, isRequired: isRequired).isDeclaredLazy else { continue }
				try refuse(property, in: body)
			}
			for (spot, target) in body.calls {
				for key in bodies[target].rowOrder {
					guard case let .value(property, _) = key, let row = bodies[target].rows[key], row.exists, row.isCaptured && row.isLazy || capturesInSendable(at: spot, in: body) else { continue }
					let source = source(of: key, at: spot, in: body, isRequired: row.isRequired)
					// Where SafeDI made the wrapper for a parameter, its instance is read where the function is made, as on 2.4.6.
					if case let .level(_, call) = body.kind {
						// A level made of a member's values takes the instance of what the library hands, as on 2.4.6.
						let makesLevel = if case .level = bodies[target].kind {
							true
						} else {
							false
						}
						let isHandedHere = if case .binding = lookup(key, at: spot, in: body, isRequired: row.isRequired) {
							true
						} else {
							false
						}
						guard source.isDeclaredLazy || isHandedHere && !makesLevel && source.isLazy && isHandedPlainLazyValue(key, by: call) else { continue }
					} else {
						guard source.isDeclaredLazy else { continue }
					}
					try refuse(property, in: bodies[target])
				}
			}
		}
	}

	/// Whether what a library's call is handed for `key` is what a plain `LazilyInstantiated` of the caller's holds.
	private func isHandedPlainLazyValue(_ key: ReadKey, by call: ConstructionScope) -> Bool {
		bodies.contains { body in
			guard case .call = body.kind, body.scope.identity === call.identity else { return false }
			return body.reads.contains { read in
				guard read.key == key else { return false }
				let source = source(of: key, at: read.spot, in: body, isRequired: read.isRequired)
				return source.isDeclaredLazy
			}
		}
	}

	/// No `@Sendable` closure captures a builder that is not `Sendable`: written, the code would not compile.
	private func refuseCapturedBuilders() throws {
		for body in bodies {
			for key in body.rowOrder {
				guard case let .value(property, _) = key, let row = body.rows[key], row.isCaptured, row.exists, property.propertyType.isAnyInstantiator, !property.propertyType.isSendable else { continue }
				throw refusal("`\(property.asSource)` is received inside a `@Sendable` function of `\(body.scope.instantiable.concreteInstantiable.asSource)`’s tree, and is not `Sendable`.")
			}
		}
	}

	private func answerReads() throws {
		while true {
			do {
				return try answerReadsOnce()
			} catch let missing as LevelNotHeld {
				guard !levelsHandedApart.contains(missing.level) else {
					throw refusal("nothing answers \(describe(.level(missing.level))) in \(bodies[0].scope.instantiable.concreteInstantiable.asSource) \(describeEnums())")
				}
				levelsHandedApart.append(missing.level)
				readsNotHandedOver = []
				for body in bodies {
					body.rows = [:]
					body.rowOrder = []
				}
			}
		}
	}

	/// The root is asked for a level that one of its types' callers does not hold.
	private struct LevelNotHeld: Error {
		let level: LevelRef
	}

	private func answerReadsOnce() throws {
		// What each body reads from above, to a fixed point over the calls.
		var changed = true
		func want(_ key: ReadKey, isRequired: Bool, in body: Body) throws {
			if case .root = body.kind {
				if case let .level(level) = key, isRootLevel(level, of: body) != nil {
					return
				}
				if isRequired, case let .level(level) = key, level.built == nil, level.key.describedType != nil {
					throw LevelNotHeld(level: level)
				}
				guard !isRequired else { throw refusal("nothing answers \(describe(key)) in \(body.scope.instantiable.concreteInstantiable.asSource) \(describeEnums())") }
				return
			}
			if body.rows[key] == nil {
				body.rows[key] = Row(isRequired: isRequired)
				body.rowOrder.append(key)
				changed = true
			} else if isRequired, body.rows[key]?.isRequired == false {
				body.rows[key]?.isRequired = true
				changed = true
			}
		}
		func read(_ key: ReadKey, at spot: Int, in body: Body, isRequired: Bool) throws {
			switch lookup(key, at: spot, in: body, isRequired: isRequired) {
			case .binding, .maker, .absent: break
			case let .notHandedOver(property):
				readsNotHandedOver.append((property, body))
			case let .member(level, enumCase):
				if isReachedThroughMember(level, at: spot, in: body) != nil {
					try read(.level(level), at: spot, in: body, isRequired: true)
				} else {
					try want(.level(level), isRequired: true, in: body)
				}
				if case .level = body.kind {
					break
				}
				for field in enumCase.values?.fields ?? [] {
					try read(self.key(reading: field.property, onlyIfAvailable: field.isReceivedOnlyIfAvailable), at: spot, in: body, isRequired: !field.isReceivedOnlyIfAvailable)
				}
			case .above:
				try want(key, isRequired: isRequired, in: body)
			}
		}
		while changed {
			changed = false
			for body in bodies.reversed() {
				for (spot, key, isRequired) in body.reads {
					try read(key, at: spot, in: body, isRequired: isRequired)
				}
				for (spot, target) in body.calls {
					for key in bodies[target].rowOrder {
						try read(key, at: spot, in: body, isRequired: bodies[target].rows[key]?.isRequired == true)
					}
				}
			}
		}
		// Which rows a value reaches, may be `nil`, or is a lazy wrapper, from the calls down.
		changed = true
		while changed {
			changed = false
			for body in bodies {
				for (spot, target) in body.calls {
					let called = bodies[target]
					for key in called.rowOrder {
						guard var row = called.rows[key] else { continue }
						let source = source(of: key, at: spot, in: body, isRequired: row.isRequired)
						let before = (row.exists, row.mayBeNil, row.isLazy, row.isDeclaredLazy)
						row.exists = row.exists || source.exists
						row.mayBeNil = row.mayBeNil || source.mayBeNil
						row.isLazy = row.isLazy || source.isLazy
						row.isDeclaredLazy = row.isDeclaredLazy || source.isDeclaredLazy
						if before != (row.exists, row.mayBeNil, row.isLazy, row.isDeclaredLazy) {
							called.rows[key] = row
							changed = true
						}
					}
				}
			}
		}
		try refuseReadsNotHandedOver()
		markCaptured()
		try refuseCapturedBuilders()
		changed = true
		while changed {
			changed = false
			for body in bodies {
				for (spot, target) in body.calls {
					for key in bodies[target].rowOrder {
						guard let row = bodies[target].rows[key], row.isLazy, row.isAlwaysSendable else { continue }
						let source = source(of: key, at: spot, in: body, isRequired: row.isRequired)
						if source.exists, !source.isLazy || !source.isSendableWrapper {
							bodies[target].rows[key]?.isAlwaysSendable = false
							changed = true
						}
					}
				}
			}
		}
		holdInstancesReadOnlyIfAvailable()
		try refuseCapturedLazyValues()
	}

	/// Where a `@Sendable` function reads a value only if available that a plain `LazilyInstantiated` of a caller's holds,
	/// the function that makes the `@Sendable` one takes the instance, as on 2.4.6.
	private func holdInstancesReadOnlyIfAvailable() {
		var holdsAny = false
		for body in bodies {
			for (spot, target) in body.calls where capturesInSendable(at: spot, in: body) {
				for key in bodies[target].rowOrder {
					guard case .value = key, let row = bodies[target].rows[key], row.exists, !row.isRequired, let above = body.rows[key], above.isDeclaredLazy, !above.isAlwaysSendable, case .above = lookup(key, at: spot, in: body, isRequired: false) else { continue }
					body.rows[key]?.isLazy = false
					body.rows[key]?.isDeclaredLazy = false
					body.rows[key]?.isHeldInstance = true
					holdsAny = true
				}
			}
		}
		guard holdsAny else { return }
		for body in bodies {
			for key in body.rowOrder {
				body.rows[key]?.isCaptured = false
			}
		}
		markCaptured()
	}

	/// Whether what `body` writes at `spot` stands in a `@Sendable` closure or local function of the body.
	/// Whether the level is a seam's carrier, whose members take their values apart, or an enum's builder struct, whose members
	/// each take a struct of them.
	private func isCarrier(_ level: LevelRef) -> Bool {
		enumsByKey[level.key].flatMap { ReservedName.seamCarrier(ofEnum: $0.type) } != nil
	}

	private func isBuilderPlace(_ enumCase: SeamSignature.ScopeEnum.Case) -> Bool {
		if case let .place(sites) = enumCase.kind {
			sites.first?.path.last?.propertyType.isAnyInstantiator == true
		} else {
			false
		}
	}

	/// What the call of a builder at `spot` was handed, where it forwards a value.
	private func forwardedValue(at spot: Int, in body: Body) -> String {
		if case .level = body.kind {
			if case let .fill(target, _) = body.members[spot].kind, !bodies[target].forwarded.isEmpty {
				return "forwarded"
			}
			return "()"
		}
		if body.items.indices.contains(spot), case let .built(target, _) = body.items[spot].kind, !bodies[target].forwarded.isEmpty {
			return "$0"
		}
		return "()"
	}

	private func isLetChild(_ enumCase: SeamSignature.ScopeEnum.Case, of level: LevelRef) -> Bool {
		isCarrier(level) && enumCase.isLetChildOfCarrier(inSendableEnum: level.key.isSendable)
	}

	/// Whether `row` hands a level that is not `Sendable` to a `@Sendable` closure, which cannot capture it: it is a function
	/// that makes the level, called where the level is read.
	private func isMade(_ key: ReadKey, _ row: Row) -> Bool {
		if case let .level(level) = key {
			row.isCaptured && !level.key.isSendable
		} else {
			false
		}
	}

	private func capturesInSendable(at spot: Int, in body: Body) -> Bool {
		if case let .level(level, _) = body.kind {
			guard level.key.isSendable, body.members.indices.contains(spot) else { return false }
			return !isLetChild(body.members[spot].enumCase, of: level)
		}
		guard body.items.indices.contains(spot) else { return false }
		let item = body.items[spot]
		if item.property.propertyType.isSendable, !item.property.propertyType.isConstant {
			return true
		}
		return item.loop >= 0 && sendableMakers(ofLoop: item.loop, in: body).contains(spot)
	}

	private func sendableMakers(ofLoop loop: Int32, in body: Body) -> Set<Int> {
		var isSendable = Set<Int>()
		var toVisit = body.items.indices.filter { body.items[$0].loop == loop && body.items[$0].property.propertyType.isSendable }
		while let member = toVisit.popLast() {
			guard isSendable.insert(member).inserted else { continue }
			toVisit += mates(of: member, in: body)
		}
		return isSendable
	}

	private func markCaptured() {
		var toVisit = [(body: Int, key: ReadKey)]()
		func mark(_ key: ReadKey, in index: Int) {
			guard bodies[index].rows[key]?.isCaptured == false else { return }
			bodies[index].rows[key]?.isCaptured = true
			// A row that takes an instance reads the caller's wrapper before the `@Sendable` function is made.
			guard bodies[index].rows[key]?.isHeldInstance == false else { return }
			toVisit.append((index, key))
		}
		// Marks the row of `body` that answers `key`, or those that answer the values a level's member takes.
		func markSource(of key: ReadKey, isRequired: Bool, at spot: Int, in index: Int) {
			switch lookup(key, at: spot, in: bodies[index], isRequired: isRequired) {
			case .above: mark(key, in: index)
			case let .member(level, enumCase):
				if isReachedThroughMember(level, at: spot, in: bodies[index]) != nil {
					markSource(of: .level(level), isRequired: true, at: spot, in: index)
				} else {
					mark(.level(level), in: index)
				}
				guard case .value = key else {
					if case .level = bodies[index].kind {
						return
					}
					for field in enumCase.values?.fields ?? [] {
						markSource(of: self.key(reading: field.property, onlyIfAvailable: field.isReceivedOnlyIfAvailable), isRequired: !field.isReceivedOnlyIfAvailable, at: spot, in: index)
					}
					return
				}
			case .binding, .maker, .absent, .notHandedOver: break
			}
		}
		var callers = [[(body: Int, spot: Int)]](repeating: [], count: bodies.count)
		for (index, body) in bodies.enumerated() {
			for (spot, target) in body.calls {
				callers[target].append((index, spot))
				if capturesInSendable(at: spot, in: body) {
					for key in bodies[target].rowOrder {
						markSource(of: key, isRequired: bodies[target].rows[key]?.isRequired == true, at: spot, in: index)
					}
				}
			}
			for (position, (spot, key, isRequired)) in body.reads.enumerated() where body.readsInAutoclosure.contains(position) || capturesInSendable(at: spot, in: body) {
				markSource(of: key, isRequired: isRequired, at: spot, in: index)
			}
		}
		for (index, body) in bodies.enumerated() {
			guard case .call = body.kind, body.scope.instantiable.declarationType == .actorType else { continue }
			// An actor's initializer takes a level that is not `Sendable` only where the level is formed: a parameter is its
			// caller's too (Swift 6.2: "sending 'level' risks causing data races").
			for (spot, key, isRequired) in body.reads {
				guard case let .level(level) = key, !level.key.isSendable else { continue }
				markSource(of: key, isRequired: isRequired, at: spot, in: index)
			}
		}
		while let (index, key) = toVisit.popLast() {
			for caller in callers[index] {
				markSource(of: key, isRequired: bodies[index].rows[key]?.isRequired == true, at: caller.spot, in: caller.body)
			}
		}
	}

	/// Has each body capture, rather than take, a value the root makes that every call of it would pass: the one value, of
	/// one item of the root, which no name of the body's own hides. A `@Sendable` function captures only a wrapper that is
	/// known to be `Sendable`. Whatever else a body reads from above stays a parameter, which is always right.
	private func captureRootValues() {
		enum Origin: Equatable {
			case item(Int)
			case several
		}
		let root = bodies[0]
		var firstOfLoop = [Int32: Int]()
		for (index, item) in root.items.enumerated() where item.loop >= 0 && firstOfLoop[item.loop] == nil {
			firstOfLoop[item.loop] = index
		}
		var origins = bodies.map { $0.rows.filter(\.value.isHeldInstance).mapValues { _ in Origin.several } }
		var changed = true
		while changed {
			changed = false
			for (index, body) in bodies.enumerated() {
				for (spot, target) in body.calls {
					for key in bodies[target].rowOrder {
						guard case .value = key, let row = bodies[target].rows[key], row.exists, origins[target][key] != .several else { continue }
						let origin: Origin? = switch lookup(key, at: spot, in: body, isRequired: row.isRequired) {
						case let .binding(binding):
							if index == 0, let item = binding.item, item < (root.items[spot].loop >= 0 ? firstOfLoop[root.items[spot].loop] ?? 0 : spot) {
								.item(item)
							} else {
								.several
							}
						case .above: index == 0 ? .several : body.rows[key]?.exists == true ? origins[index][key] : .several
						case .maker, .member, .absent, .notHandedOver: .several
						}
						guard let origin else { continue }
						if origins[target][key] == nil {
							origins[target][key] = origin
							changed = true
						} else if origins[target][key] != origin {
							origins[target][key] = .several
							changed = true
						}
					}
				}
			}
		}
		for (index, body) in bodies.enumerated() where index != 0 {
			var names = Set(body.items.map(\.property.label) + body.forwarded.map(\.label))
			if case .level = body.kind {
				names.formUnion(namesTaken(in: body))
			}
			for (key, origin) in origins[index] {
				guard case let .item(item) = origin else { continue }
				let property = root.items[item].property
				guard !names.contains(property.label), !body.isSendable || (property.propertyType.isSendable && !property.propertyType.isConstant) else { continue }
				body.rows[key]?.capturedItem = item
			}
		}
	}

	/// The item of the root each function has to stand after: the last whose value it, or a function it calls, captures.
	private func itemsBeforeFunctions() -> [Int] {
		var last = bodies.map { $0.rows.values.compactMap(\.capturedItem).max() ?? -1 }
		var changed = true
		while changed {
			changed = false
			// What is called first, which its callers follow.
			for (index, body) in bodies.enumerated().reversed() where index != 0 {
				for (_, target) in body.calls where last[target] > last[index] {
					last[index] = last[target]
					changed = true
				}
			}
		}
		return last
	}

	private struct Source {
		var expression = "nil"
		var exists = false
		var mayBeNil = true
		var isLazy = false
		var isSendableWrapper = false
		var isDeclaredLazy = false
		/// The field of a member's values it stands in, where a closure would capture the whole struct for it.
		var field: Int?

		/// The value, read out of the wrapper that holds it.
		var value: String {
			isLazy ? "\(expression).\(Dependency.lazilyInstantiatedInstancePropertyName)" : expression
		}
	}

	private func isLazy(_ declared: Property, readAs read: Property) -> Bool {
		declared.asUnwrappedProperty.typeDescription != read.typeDescription
	}

	/// What a call or a read at `spot` finds for `key`.
	private func source(of key: ReadKey, at spot: Int, in body: Body, isRequired: Bool) -> Source {
		func source(_ declared: Property, _ expression: String, field: Int? = nil, isDeclaredHere: Bool = true) -> Source {
			guard case let .value(read, _) = key else { return Source() }
			let isLazy = isLazy(declared, readAs: read)
			// What a lazy wrapper of an optional holds may be `nil`, and the wrapper itself never is.
			let mayBeNil = isLazy ? declared.typeDescription.lazilyInstantiatedInstanceType?.isOptional == true : declared.typeDescription.isOptional
			return Source(expression: expression, exists: true, mayBeNil: mayBeNil, isLazy: isLazy, isSendableWrapper: declared.propertyType.isSendable, isDeclaredLazy: isDeclaredHere && isLazy && !declared.propertyType.isSendable, field: field)
		}
		switch lookup(key, at: spot, in: body, isRequired: isRequired) {
		case let .binding(binding):
			if let field = binding.field {
				capturedFields?[field]?.isRead = true
			}
			return source(binding.property, binding.expression, field: binding.field, isDeclaredHere: binding.item != nil)
		case let .maker(index):
			return source(body.items[index].property, "\(makerName(of: index, in: body))()")
		case .absent, .notHandedOver:
			return Source()
		case let .member(level, enumCase):
			return Source(expression: memberExpression(level, enumCase, at: spot, in: body), exists: true, mayBeNil: false)
		case .above:
			if case let .level(level) = key, let builder = isRootLevel(level, of: body) {
				return Source(expression: builder.internalName, exists: true, mayBeNil: false)
			}
			guard let row = body.rows[key], row.exists else { return Source() }
			if let item = row.capturedItem {
				let property = bodies[0].items[item].property
				return source(property, property.label)
			}
			return Source(expression: isMade(key, row) ? "\(row.name)()" : row.name, exists: true, mayBeNil: row.mayBeNil, isLazy: row.isLazy, isSendableWrapper: row.isCaptured || row.isAlwaysSendable, isDeclaredLazy: row.isDeclaredLazy)
		}
	}

	private func describe(_ key: ReadKey) -> String {
		switch key {
		case let .value(property, acceptsOptional): "\(property.asSource)\(acceptsOptional ? "?" : "")"
		case let .level(level): "level \(level.key.seamType.asSource) \(level.key.describedType?.asSource ?? "root")\(level.key.isSendable ? " @Sendable" : "")"
		}
	}

	private func describeEnums() -> String {
		ownEnums.map { scopeEnum in
			"\nENUM \(describe(.level(.over(scopeEnum.key, nil)))) \(scopeEnum.type.asSource) hole \(scopeEnum.key.holeType.builtType.asSource): " + scopeEnum.cases.map { enumCase in
				let kind = switch enumCase.kind {
				case let .place(sites): "place " + sites.map { site in site.path.map(\.asSource).joined(separator: "/") }.joined(separator: " | ")
				case let .nested(key, _, _): "nested " + describe(.level(.over(key, nil)))
				case let .inner(key, _, _): "inner " + describe(.level(.over(key, nil)))
				case let .fill(inner, type, key, _, _): "fill " + describe(.level(.over(inner, nil))) + (type == nil ? " flat" : "") + " over " + describe(.level(.over(key, nil)))
				}
				return "\(enumCase.name) \(kind)"
			}.joined(separator: " ; ")
		}.joined()
	}

	private func nameRows() {
		for body in bodies {
			var taken = Set(body.items.map(\.property.label) + body.forwarded.map(\.label))
			if case .level = body.kind {
				taken.formUnion(namesTaken(in: body))
				taken.remove("")
			}
			for item in body.rows.values.compactMap(\.capturedItem) {
				taken.insert(bodies[0].items[item].property.label)
			}
			for key in body.rowOrder {
				guard var row = body.rows[key] else { continue }
				if let item = row.capturedItem {
					row.name = bodies[0].items[item].property.label
					body.rows[key] = row
					continue
				}
				let stem: String = switch key {
				case let .value(property, _):
					property.label
				case let .level(level):
					levelName(level)
				}
				var name = stem
				var suffix = 1
				while !taken.insert(name).inserted {
					name = "\(stem)_above\(suffix == 1 ? "" : "\(suffix)")".spelledAsJoinedIdentifier
					suffix += 1
				}
				row.name = name
				body.rows[key] = row
			}
		}
	}

	private func levelName(_ level: LevelRef) -> String {
		let carrier = enumsByKey[level.key].map { ReservedName.seamCarrier(ofEnum: $0.type)?.name ?? [$0.rootTypeName, $0.typeName].compactMap(\.self).joined(separator: "_") } ?? "level"
		return "\(carrier)_level\(level.built.map { "_\(levelName($0))" } ?? "")".spelledAsJoinedIdentifier
	}

	private var makerNames = [String: String]()

	private func makerName(of item: Int, in body: Body) -> String {
		let key = "\(ObjectIdentifier(body).hashValue) \(item)"
		if let name = makerNames[key] {
			return name
		}
		let name = uniqueName("\(ReservedName.builderFunctionNamePrefix)make_\(body.items[item].property.label)".spelledAsJoinedIdentifier)
		makerNames[key] = name
		return name
	}

	// MARK: Spelling

	private func levelType(_ level: LevelRef) -> TypeDescription {
		guard let scopeEnum = enumsByKey[level.key] else { return .void(.tuple) }
		return ReservedName.levelType(ofEnum: scopeEnum.type, built: level.built.map(levelType) ?? spelledBuiltTypes[level.key.holeType.builtType] ?? level.key.holeType.builtType)
	}

	private func wrapperName(isSendable: Bool) -> String {
		isSendable ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType
	}

	/// The parameter `row` of `body` is, or `nil` where no call has anything to pass.
	private func parameter(_ key: ReadKey, of body: Body) -> Property? {
		guard let row = body.rows[key], row.exists, row.capturedItem == nil else { return nil }
		switch key {
		case let .value(property, _):
			var type = property.typeDescription
			if case let .some(constraint) = type {
				type = .any(constraint)
			}
			if row.mayBeNil {
				type = .optional(type)
			}
			if row.isLazy {
				type = .simple(name: wrapperName(isSendable: row.isCaptured || row.isAlwaysSendable), generics: [type])
			}
			return Property(label: row.name, typeDescription: type)
		case let .level(level):
			return Property(label: row.name, typeDescription: levelType(level))
		}
	}

	/// The value as a lazy wrapper of `type`, optional where `mayBeNil`: the wrapper that holds it where it is of that type.
	private func wrapped(_ source: Source, of type: TypeDescription, mayBeNil: Bool, isSendable: Bool) -> String {
		if source.exists, source.isLazy, source.isSendableWrapper == isSendable, source.mayBeNil == mayBeNil {
			return source.expression
		}
		let wrapper = TypeDescription.simple(name: wrapperName(isSendable: isSendable), generics: [mayBeNil ? .optional(type) : type]).asSource
		if source.exists, !source.isLazy, source.field != nil, capturedFields == nil {
			// The value alone, never the struct it stands in.
			return "\(wrapper)({ [instance = \(source.expression)] in instance })"
		}
		if isSendable, source.exists, source.isLazy, !source.isSendableWrapper {
			// No `@Sendable` closure can capture the wrapper, so it hands on the instance.
			return "\(wrapper)({ [instance = \(source.value)] in instance })"
		}
		return "\(wrapper)({ \(source.value) })"
	}

	/// The arguments a call of `target` at `spot` passes for its rows.
	private func arguments(toCall target: Int, at spot: Int, in body: Body, replacingLevelsWith bound: [ReadKey: String] = [:]) -> [String] {
		let called = bodies[target]
		return called.rowOrder.compactMap { key in
			guard let row = called.rows[key], row.exists, row.capturedItem == nil else { return nil }
			let label = row.name.spelledAsArgumentLabel
			if let name = bound[key] {
				return "\(label): \(name)"
			}
			let source = source(of: key, at: spot, in: body, isRequired: row.isRequired)
			if isMade(key, row) {
				if case .above = lookup(key, at: spot, in: body, isRequired: row.isRequired), let above = body.rows[key], isMade(key, above) {
					return "\(label): \(above.name)"
				}
				return "\(label): { \(source.expression) }"
			}
			if row.isLazy, case let .value(property, _) = key {
				return "\(label): \(wrapped(source, of: property.typeDescription, mayBeNil: row.mayBeNil, isSendable: row.isCaptured || row.isAlwaysSendable))"
			}
			return "\(label): \(source.value)"
		}
	}

	private func memberExpression(_ level: LevelRef, _ enumCase: SeamSignature.ScopeEnum.Case, at spot: Int, in body: Body) -> String {
		let member = memberCall(level, enumCase, at: spot, in: body)
		return level.built != nil && isBuilderPlace(enumCase) ? "\(member)(\(forwardedValue(at: spot, in: body)))" : member
	}

	private func memberCall(_ level: LevelRef, _ enumCase: SeamSignature.ScopeEnum.Case, at spot: Int, in body: Body) -> String {
		let holder = isRootLevel(level, of: body)?.internalName ?? isReachedThroughMember(level, at: spot, in: body).map { memberCall($0, $1, at: spot, in: body) } ?? body.rows[.level(level)].map { isMade(.level(level), $0) ? "\($0.name)()" : $0.name } ?? "missing"
		let access = "\(holder).\(enumCase.name.spelledAsMemberReference)"
		if isLetChild(enumCase, of: level) {
			return access
		}
		let fields = enumCase.values?.fields ?? []
		if case let .level(own, _) = body.kind, let member = body.members.indices.contains(spot) ? body.members[spot] : nil, own.key == level.key {
			// The values the member itself was handed, handed on.
			guard let use = member.use else { return "\(access)(\(ReservedName.seamCarrier(ofEnum: enumsByKey[own.key]?.type ?? .void(.tuple)) == nil ? "values" : ""))" }
			return "\(access)(\(use.parameterNames(of: fields, inPayloadNamed: "values").joined(separator: ", ")))"
		}
		func fieldValue(_ field: SeamSignature.Hole.Field) -> String {
			let source = source(of: key(reading: field.property, onlyIfAvailable: field.isReceivedOnlyIfAvailable), at: spot, in: body, isRequired: !field.isReceivedOnlyIfAvailable)
			if let memoType = field.memoType {
				return wrapped(source, of: field.property.typeDescription.unwrapped, mayBeNil: field.property.typeDescription.isOptional, isSendable: memoType.propertyType.isSendable)
			}
			return source.value
		}
		guard let scopeEnum = enumsByKey[level.key], let levelName = SeamCarrierValues.level(ofEnum: scopeEnum.type) else {
			guard !isCarrier(level), let scopeEnum = enumsByKey[level.key], let name = enumCase.memberValuesTypeName ?? enumCase.values?.typeName else { return "\(access)()" }
			return "\(access)(\(TypeDescription.nested(name: name, parentType: scopeEnum.type, generics: []).asSource)(\(fields.map { "\($0.property.label.spelledAsArgumentLabel): \(fieldValue($0))" }.joined(separator: ", "))))"
		}
		let use = (carrierValues[scopeEnum.key.seamType] ?? SeamCarrierValues()).use(ofLevel: levelName, count: fields.count)
		var arguments = [String]()
		if let end = use.structEnd {
			var previous: String?
			var start = 0
			for runEnd in use.ends where runEnd <= end {
				let parts = (previous.map { ["\(SeamCarrierValues.previousName): \($0)"] } ?? []) + fields[start..<runEnd].map { "\($0.property.label.spelledAsArgumentLabel): \(fieldValue($0))" }
				let made = "\(SeamCarrierValues.structType(ofLevel: levelName, end: runEnd, qualifiedBy: nil).asSource)(\(parts.joined(separator: ", ")))"
				if bindsStructs, end >= minimumBoundStructEnd {
					if structNames[made] == nil {
						structNames[made] = "__safeDI__values\(structNames.count)"
						structLines.append("let \(structNames[made] ?? "") = \(made)")
					}
					previous = structNames[made]
				} else {
					previous = made
				}
				start = runEnd
			}
			if let previous {
				arguments.append(previous)
			}
		}
		arguments += fields[use.extras].map(fieldValue)
		return "\(access)(\(arguments.joined(separator: ", ")))"
	}

	/// The construction of `body`'s type, its reads answered at `spot` of `reader`: the body itself, or, for a type that
	/// builds nothing, the body that builds it in place.
	private func construction(of body: Body, at spot: Int, in reader: Body) throws -> String {
		let instantiable = body.scope.instantiable
		let target: ConstructionTarget = instantiable.declarationType == .extensionType ? .instantiate(instantiable.concreteInstantiable) : .initializer(instantiable.concreteInstantiable)
		guard let initializer = instantiable.initializer else { return Expression.construction(.incorrectlyConfigured(target), arguments: "").spelled }
		var arguments = try initializer.createInitializerArguments(given: instantiable.dependencies).map { argument, dependency -> String in
			guard case let .received(onlyIfAvailable) = dependency.source else { return argument.spelled }
			let source = source(of: key(reading: dependency.property, onlyIfAvailable: onlyIfAvailable), at: spot, in: reader, isRequired: !onlyIfAvailable)
			return "\(argument.label.spelledAsArgumentLabel): \(source.value)"
		}
		for (label, key, index) in body.levelArguments {
			let value: String = if let index {
				"\(bodies[index].name)(\(self.arguments(toCall: index, at: 0, in: body).joined(separator: ", ")))"
			} else {
				source(of: .level(.over(key, nil)), at: 0, in: body, isRequired: true).expression
			}
			arguments.append("\(label): \(value)")
		}
		return Expression.construction(target, arguments: arguments.joined(separator: ", ")).spelled
	}

	private func isBuiltInPlace(_ body: Body) -> Bool {
		if case .type = body.kind {
			body.items.isEmpty && body.forwarded.isEmpty
		} else {
			false
		}
	}

	private func indented(_ lines: [String]) -> [String] {
		lines.flatMap { $0.split(separator: "\n", omittingEmptySubsequences: false) }.map { ScopeGenerator.standardIndent + $0 }
	}

	private func erasedValue(_ expression: String, as type: TypeDescription, isErased: Bool) -> String {
		Expression.spelledConstruction(expression).erased(to: type, where: isErased).spelled
	}

	/// The lines that bind each level the item at `spot` hands on, and what each is bound as.
	private var plainLevelLines = Set<String>()

	private func levelBindings(toCall target: Int, at spot: Int, in body: Body) -> (lines: [String], names: [ReadKey: String]) {
		var lines = [String]()
		var names = [ReadKey: String]()
		for key in bodies[target].rowOrder {
			guard case let .level(level) = key, case .member = lookup(key, at: spot, in: body, isRequired: true) else { continue }
			// A `@Sendable` builder cannot capture a level that is not `Sendable`, so each call of it has its own.
			guard level.key.isSendable || !body.items[spot].property.propertyType.isSendable, bodies[target].rows[key].map({ !isMade(key, $0) }) == true else { continue }
			let stem = "\(levelName(level))_\(body.items[spot].property.label)"
			var name = stem.spelledAsJoinedIdentifier
			var suffix = 2
			while names.values.contains(name) {
				name = "\(stem)_\(suffix)".spelledAsJoinedIdentifier
				suffix += 1
			}
			// Each struct of values is made once, so that a member's call does not write every value declared above it again.
			structLines = []
			bindsStructs = body.items[spot].loop < 0
			minimumBoundStructEnd = 4
			let expression = source(of: key, at: spot, in: body, isRequired: true).expression
			bindsStructs = false
			minimumBoundStructEnd = 0
			guard !expression.contains("$0") else { continue }
			lines += structLines
			let line = "let \(name) = \(expression)"
			lines.append(line)
			if !level.key.isSendable {
				plainLevelLines.insert(line)
			}
			names[key] = name
		}
		return (lines, names)
	}

	/// The value of the wrapper or constant the item at `spot` binds, and the lines before it.
	private func itemValue(at spot: Int, in body: Body) throws -> (lines: [String], value: String, isInPlace: Bool) {
		let item = body.items[spot]
		let property = item.property
		switch item.kind {
		case .unavailable:
			return ([], "nil", false)
		case let .alias(fulfilling, _, onlyIfAvailable, _):
			return ([], source(of: key(reading: fulfilling, onlyIfAvailable: onlyIfAvailable), at: spot, in: body, isRequired: !onlyIfAvailable).value, false)
		case .hole:
			guard let (level, enumCase) = ownLevel(of: body, at: property, isSendable: body.isSendable, matching: { enumCase, _ in
				if case let .place(sites) = enumCase.kind {
					sites.contains { $0.path.last == property }
				} else {
					false
				}
			}) else { return ([], "nil", false) }
			let expression = memberExpression(level, enumCase, at: spot, in: body)
			let unwrapped = property.typeDescription.unwrapped
			if property.propertyType.isConstant {
				structLines = []
				bindsStructs = true
				let expression = memberExpression(level, enumCase, at: spot, in: body)
				bindsStructs = false
				return (structLines, expression, false)
			}
			if property.propertyType.isAnyInstantiator {
				return ([], "\(unwrapped.spelledForConstruction)(\(expression))", false)
			}
			return ([], "\(unwrapped.spelledForConstruction)({ \(expression) })", false)
		case let .built(target, isErased):
			let called = bodies[target]
			if property.propertyType.isConstant {
				if isBuiltInPlace(called) {
					return try ([], erasedValue(construction(of: called, at: spot, in: body), as: property.typeDescription.unwrapped, isErased: isErased), true)
				}
				let bound = levelBindings(toCall: target, at: spot, in: body)
				return (bound.lines, erasedValue("\(called.name)(\(arguments(toCall: target, at: spot, in: body, replacingLevelsWith: bound.names).joined(separator: ", ")))", as: property.typeDescription.unwrapped, isErased: isErased), false)
			}
			let bound = levelBindings(toCall: target, at: spot, in: body)
			let arguments = arguments(toCall: target, at: spot, in: body, replacingLevelsWith: bound.names)
			if property.propertyType.isAnyInstantiator {
				let forwarded = TypeKeyLayout.spreadForwardedArguments(of: called.forwarded)
				return (bound.lines, ScopeGenerator.instantiatorExpression(of: property, spelledForConstruction: property.typeDescription.unwrapped.spelledForConstruction, isErased: isErased, handing: called.name, forwardedArguments: (forwarded + arguments).joined(separator: ", "), onOneLine: false), false)
			}
			return (bound.lines, ScopeGenerator.lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: called.name, cycleArguments: arguments.joined(separator: ", "), erasedToConcreteExistential: isErased), false)
		}
	}

	private func binding(at spot: Int, in body: Body) throws -> [String] {
		let item = body.items[spot]
		let property = item.property
		let (lines, value, isInPlace) = try itemValue(at: spot, in: body)
		switch item.kind {
		case .unavailable:
			return ["let \(property.asSource) = nil"]
		case let .alias(fulfilling, isErased, onlyIfAvailable, reference):
			let source = source(of: key(reading: fulfilling, onlyIfAvailable: onlyIfAvailable), at: spot, in: body, isRequired: !onlyIfAvailable)
			let code = source.exists
				? ScopeGenerator.aliasDeclaration(of: property, fulfilledBy: value, ofType: fulfilling.typeDescription, erasedToConcreteExistential: isErased, fulfillingValueMayBeOptional: source.mayBeNil)
				: "let \(property.asSource) = nil"
			return [ScopeGenerator.referencingDeclaration(of: code, by: reference)]
		case .hole:
			let unwrapped = property.typeDescription.unwrapped
			let annotates = property.propertyType.isConstant || property.typeDescription.asSource != unwrapped.spelledForConstruction
			return lines + ["\(annotates ? "let \(property.asSource)" : "let \(property.label)") = \(value)"]
		case let .built(target, isErased):
			let isExtension = bodies[target].scope.instantiable.declarationType == .extensionType
			let rule: BindingDeclaration.AnnotationRule = if property.propertyType.isConstant {
				.constant(isErased: isErased, constructedTypeIsPropertyType: property.typeDescription == bodies[target].scope.instantiable.concreteInstantiable, hasBuilderFunction: !isInPlace, isExtension: isExtension)
			} else if property.propertyType.isAnyInstantiator {
				.instantiator(isExtension: isExtension, constructionSpellsPropertyType: property.typeDescription.asSource == property.typeDescription.unwrapped.spelledForConstruction)
			} else {
				.lazilyInstantiated
			}
			return lines + ["\(BindingDeclaration(property: property, rule: rule).spelled) = \(value)"]
		}
	}

	/// The members of a loop of builders: a function that makes each, which any of them calls to have a mate made again,
	/// then the bindings.
	private func loopLines(_ members: [Int], in body: Body) throws -> [String] {
		let isSendable = sendableMakers(ofLoop: body.items[members[0]].loop, in: body)
		var lines = [String]()
		var values = [Int: (lines: [String], value: String)]()
		for member in members {
			let (before, value, _) = try itemValue(at: member, in: body)
			// A level no mate is handed to is formed once, outside the functions, which then keep none of the values it is
			// formed from.
			let hoisted = Set(before.filter { !$0.contains("make_") && (!isSendable.contains(member) || !plainLevelLines.contains($0)) })
			lines += before.filter(hoisted.contains)
			values[member] = (before.filter { !hoisted.contains($0) }, value)
		}
		for member in members {
			guard let (before, value) = values[member] else { continue }
			lines.append("\(ScopeGenerator.localFunctionPrefix(isSendable: isSendable.contains(member)))func \(makerName(of: member, in: body))() -> \(body.items[member].property.typeDescription.asSource) {")
			lines += indented(before + ["return \(value)"])
			lines.append("}")
		}
		for member in members {
			lines.append("let \(body.items[member].property.label) = \(makerName(of: member, in: body))()")
		}
		return lines
	}

	private func mates(of member: Int, in body: Body) -> [Int] {
		var keys = body.reads.filter { $0.spot == member }.map { ($0.key, $0.isRequired) }
		for (spot, target) in body.calls where spot == member {
			keys += bodies[target].rowOrder.map { ($0, bodies[target].rows[$0]?.isRequired == true) }
		}
		var mates = [Int]()
		func visit(_ key: ReadKey, _ isRequired: Bool) {
			switch lookup(key, at: member, in: body, isRequired: isRequired) {
			case let .maker(index): mates.append(index)
			case let .member(_, enumCase):
				for field in enumCase.values?.fields ?? [] {
					visit(self.key(reading: field.property, onlyIfAvailable: field.isReceivedOnlyIfAvailable), !field.isReceivedOnlyIfAvailable)
				}
			case .binding, .absent, .notHandedOver, .above: break
			}
		}
		for (key, isRequired) in keys {
			visit(key, isRequired)
		}
		return mates
	}

	private func itemLines(of body: Body, functionsAfterItem: [Int: [String]] = [:]) throws -> [String] {
		structNames = [:]
		var lines = [String]()
		var written = Set<Int>()
		for spot in body.items.indices where !written.contains(spot) {
			defer {
				let loop = body.items[spot].loop
				for item in body.items.indices where item == spot || loop >= 0 && body.items[item].loop == loop {
					lines += functionsAfterItem[item] ?? []
				}
			}
			let loop = body.items[spot].loop
			if loop >= 0 {
				let members = body.items.indices.filter { body.items[$0].loop == loop }
				written.formUnion(members)
				lines += try loopLines(members, in: body)
			} else {
				lines += try binding(at: spot, in: body)
			}
		}
		return lines
	}

	private func functionLines(_ body: Body) throws -> [String] {
		// A name can be a typealias of a closure in one type's module and a struct in another's, so what a type's function
		// spells is what that type takes and hands on. A level belongs to no one type.
		let typesDeclaredEscaping = switch body.kind {
		case .type, .call: body.scope.typesDeclaredEscaping
		case .root, .level: typesDeclaredEscaping
		}
		let rows = body.rowOrder.compactMap { key -> String? in
			guard let parameter = parameter(key, of: body) else { return nil }
			if let row = body.rows[key], isMade(key, row) {
				return "\(row.name): @escaping @Sendable () -> \(parameter.typeDescription.asSource)"
			}
			return parameter.functionParameterSource(amongTypesDeclaredEscaping: typesDeclaredEscaping)
		}
		let parameters = (body.forwarded.map { $0.functionParameterSource(amongTypesDeclaredEscaping: typesDeclaredEscaping) } + rows).joined(separator: ", ")
		let returned: String
		var lines: [String]
		switch body.kind {
		case .root:
			return try itemLines(of: body)
		case .type:
			returned = body.scope.instantiable.concreteInstantiable.asSource
			lines = try itemLines(of: body)
			lines.append("return \(try construction(of: body, at: body.items.count, in: body))")
		case let .call(call):
			returned = body.scope.instantiable.concreteInstantiable.asSource
			lines = [call.callGuard(for: body.scope.instantiable.concreteInstantiable).spelled, "return \(try construction(of: body, at: 0, in: body))"]
		case let .level(level, _):
			returned = levelType(level).asSource
			lines = try [".init(\(body.members.indices.map { try memberLine($0, in: body, of: level) }.joined(separator: ", ")))"]
		}
		return ["\(ScopeGenerator.localFunctionPrefix(isSendable: body.isSendable))func \(body.name)(\(parameters)) -> \(returned) {"] + indented(lines) + ["}"]
	}

	/// The name each value of the struct a member is handed has in the closure being written, and whether the closure reads it.
	private var capturedFields: [Int: (name: String, isRead: Bool)]?

	/// What `write` writes for a builder the member returns, each value of the member's it reads captured apart, so that the
	/// builder keeps none of the others.
	private func capturingFields(of member: Member, in body: Body, _ write: () throws -> String) rethrows -> (captures: [String], call: String) {
		let fields = member.enumCase.values?.fields ?? []
		var taken = namesTaken(in: body)
		var names = [Int: (name: String, isRead: Bool)]()
		for (index, field) in fields.enumerated() {
			names[index] = (unusedName("values_\(field.property.label)".spelledAsJoinedIdentifier, among: &taken), false)
		}
		capturedFields = names
		defer { capturedFields = nil }
		let call = try write()
		let captures = fields.indices.compactMap { index in
			capturedFields?[index].flatMap { $0.isRead ? "\($0.name) = \(fieldPath(index, of: member))" : nil }
		}
		return (captures, call)
	}

	/// The names a function of a level spells of its own: its parameters, its members', and what its closures bind.
	private func namesTaken(in body: Body) -> Set<String> {
		Set(body.rows.values.map(\.name)).union(["values", "forwarded", "instance"]).union(body.members.flatMap { member in
			member.use?.parameterNames(of: member.enumCase.values?.fields ?? [], inPayloadNamed: "values") ?? []
		})
	}

	private func unusedName(_ name: String, among taken: inout Set<String>) -> String {
		var unused = name
		var suffix = 2
		while !taken.insert(unused).inserted {
			unused = "\(name)_\(suffix)".spelledAsJoinedIdentifier
			suffix += 1
		}
		return unused
	}

	/// The builders of levels a call of `target` in a builder the member returns takes from another level's member, captured by
	/// that builder, so that it keeps none of the values the member hands over.
	private func capturedLevelBuilders(toCall target: Int, at spot: Int, in body: Body) -> (captures: [String], names: [ReadKey: String]) {
		var captures = [String]()
		var names = [ReadKey: String]()
		var taken = namesTaken(in: body)
		for key in bodies[target].rowOrder {
			guard let row = bodies[target].rows[key], row.exists, !isMade(key, row),
			      case let .member(of: level, enumCase) = lookup(key, at: spot, in: body, isRequired: row.isRequired),
			      level.built != nil, isBuilderPlace(enumCase)
			else { continue }
			let name = unusedName("\(row.name)_builder", among: &taken)
			captures.append("\(name) = \(memberCall(level, enumCase, at: spot, in: body))")
			names[key] = "\(name)(\(forwardedValue(at: spot, in: body)))"
		}
		return (captures, names)
	}

	/// How a member reads the value of its field at `index`, its lazy wrapper where it has one.
	private func fieldPath(_ index: Int, of member: Member) -> String {
		let fields = member.enumCase.values?.fields ?? []
		let field = fields[index]
		return member.use?.read(ofFieldAt: index, of: fields, inPayloadNamed: "values", bindingMemo: true) ?? "values.\((field.memoType == nil ? field.property.label : field.memoName).spelledAsMemberReference)"
	}

	private func memberLine(_ spot: Int, in body: Body, of level: LevelRef) throws -> String {
		let member = body.members[spot]
		let fields = member.enumCase.values?.fields ?? []
		let names = member.use?.parameterNames(of: fields, inPayloadNamed: "values") ?? []
		let value: String
		switch member.kind {
		case .nothing:
			value = "nil"
		case .passedUp:
			value = memberExpression(level, member.enumCase, at: spot, in: body)
		case let .level(_, target):
			// A place that holds a builder returns what a call of the builder makes, the level too.
			if isBuilderPlace(member.enumCase), level.built != nil {
				let builders = capturedLevelBuilders(toCall: target, at: spot, in: body)
				let captured = capturingFields(of: member, in: body) {
					"\(bodies[target].name)(\(arguments(toCall: target, at: spot, in: body, replacingLevelsWith: builders.names).joined(separator: ", ")))"
				}
				let captures = captured.captures + builders.captures
				value = "{ \(captures.isEmpty ? "" : "[\(captures.joined(separator: ", "))] ")_ in \(captured.call) }"
				break
			}
			let call = "\(bodies[target].name)(\(arguments(toCall: target, at: spot, in: body).joined(separator: ", ")))"
			value = call
		case let .fill(target, hole):
			let called = bodies[target]
			let property = hole.property
			if property.propertyType.isAnyInstantiator {
				let forwarded = called.forwarded.map {
					CallArgument(label: $0.label, source: .forwardedSpread(label: $0.label, isOnly: called.forwarded.count == 1, spreadName: "forwarded")).spelled
				}
				let builders = capturedLevelBuilders(toCall: target, at: spot, in: body)
				let captured = capturingFields(of: member, in: body) {
					erasedValue("\(called.name)(\((forwarded + arguments(toCall: target, at: spot, in: body, replacingLevelsWith: builders.names)).joined(separator: ", ")))", as: property.typeDescription.unwrapped.asInstantiatedType, isErased: hole.erasedToConcreteExistential)
				}
				let captures = captured.captures + builders.captures
				value = "{ \(captures.isEmpty ? "" : "[\(captures.joined(separator: ", "))] ")\(forwarded.isEmpty ? "_" : "forwarded") in \(captured.call) }"
			} else if isBuiltInPlace(called) {
				value = try erasedValue(construction(of: called, at: spot, in: body), as: property.typeDescription.unwrapped.asInstantiatedType, isErased: hole.erasedToConcreteExistential)
			} else {
				value = erasedValue("\(called.name)(\(arguments(toCall: target, at: spot, in: body).joined(separator: ", ")))", as: property.typeDescription.unwrapped.asInstantiatedType, isErased: hole.erasedToConcreteExistential)
			}
		}
		let label = member.enumCase.name.spelledAsArgumentLabel
		if isLetChild(member.enumCase, of: level) {
			return "\(label): \(value)"
		}
		guard isCarrier(level) else { return "\(label): { \(value.contains("values") ? "values" : "_") in \(value) }" }
		let namesRead = names.map { value.contains($0) ? $0 : "_" }
		return "\(label): { \(names.isEmpty ? "" : "\(namesRead.joined(separator: ", ")) in ")\(value) }"
	}

	/// The root's body: every function, then what the root binds.
	func statements() throws -> [GeneratedCode] {
		var lines = [String]()
		var functionsAfterItem = [Int: [String]]()
		let itemsBefore = itemsBeforeFunctions()
		let calledByName = bodiesCalledByName()
		for (index, body) in bodies.enumerated().dropFirst() where !isBuiltInPlace(body) || calledByName.contains(index) {
			let function = try functionLines(body)
			if itemsBefore[index] < 0 {
				lines += function
			} else {
				functionsAfterItem[itemsBefore[index], default: []] += function
			}
		}
		lines += try itemLines(of: bodies[0], functionsAfterItem: functionsAfterItem)
		return lines.isEmpty ? [] : [.text(GeneratedCodeText.indentingNonEmptyLines(of: lines.joined(separator: "\n"), by: ScopeGenerator.standardIndent + ScopeGenerator.standardIndent))]
	}

	/// What the functions of each of the world's variants take, which the check of what `@Sendable` functions capture reads.
	func functionParametersByVariant() -> [[Property]] {
		var parameters = [ObjectIdentifier: [Property]]()
		for body in bodies {
			for key in body.rowOrder {
				if case let .value(property, _) = key, body.rows[key]?.exists == true, parameters[ObjectIdentifier(body.scope.identity)]?.contains(where: { $0.label == property.label }) != true {
					parameters[ObjectIdentifier(body.scope.identity), default: []].append(property)
				}
			}
		}
		return (0..<world.variantCount).map { parameters[ObjectIdentifier(world.scope(of: world.declaration(of: VariantID($0))).identity)] ?? [] }
	}

	/// The bodies something calls by name rather than writes in place.
	private func bodiesCalledByName() -> Set<Int> {
		var called = Set<Int>()
		for caller in bodies {
			for item in caller.items {
				if case let .built(target, _) = item.kind, !item.property.propertyType.isConstant {
					called.insert(target)
				}
			}
			for member in caller.members {
				if case let .fill(target, hole) = member.kind, hole.property.propertyType.isAnyInstantiator {
					called.insert(target)
				}
			}
		}
		return called
	}
}

extension SeamSignature.Hole.UncarriedDeclaration {
	fileprivate var passingUpSeam: TypeDescription? {
		if case let .boundByPassingUpSeam(seam, _, _) = reason {
			seam
		} else {
			nil
		}
	}
}

extension DependencyTreeGenerator {
	/// `instantiable`'s code laid out from the shared table, a root that is no seam.
	static func sharedReachLayout(of instantiable: Instantiable, world: TypeFactsGraph) throws -> NodeRecordsLayout {
		let sharedReach = try SharedReach(world: world, seamRoot: nil, seam: nil)
		let statements = try sharedReach.statements()
		let code = try ScopeGenerator.rootInitializer(of: instantiable)?.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim))) ?? .empty
		return NodeRecordsLayout(sharedReach: code, functionParametersByVariant: sharedReach.functionParametersByVariant())
	}

	static func sharedReachLayout(ofSeam instantiable: Instantiable, seamRoot: ScopeGenerator.SeamRoot, world: TypeFactsGraph) throws -> NodeRecordsLayout {
		try LocalFunctionInlining.$isNeverInlined.withValueInItsOwnFrame(true) {
			let sharedReach = try SharedReach(world: world, seamRoot: seamRoot, seam: instantiable)
			let statements = try sharedReach.statements()
			return try NodeRecordsLayout(sharedReach: .text(ScopeGenerator.seamRootCode(
				of: instantiable,
				seamRoot: seamRoot,
				narrowestTierStatements: statements,
				unavailableProperties: [],
				typesDeclaredEscaping: sharedReach.typesDeclaredEscaping,
				loopLevelsTypesInTree: [:],
			)), functionParametersByVariant: sharedReach.functionParametersByVariant())
		}
	}
}
