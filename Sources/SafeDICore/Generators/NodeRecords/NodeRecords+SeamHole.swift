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
	/// The claim of `declaration` as a hole its scope declares, `nil` for any other node. A hole's place is its own
	/// node's, so it discharges the refusal of a hole (`renameOrHole`). A hole beside a sibling on a cycle is refused: a
	/// cycle-closing scope beneath that sibling can rename the hole's builder function apart
	/// (`ScopeGenerator.builderFunctionNames(for:enclosingFunctionNames:)`), which the cycle stage decides. One the tree
	/// reaches along more than one path has a place for each path (`NodeRecords+SeamHolePaths.swift`), which the walk
	/// refuses only where a route to the hole meets a cycle or a path to it passes a wrapper (`holeOnSeveralPaths`). A hole
	/// is never a member of a loop of builders: it receives nothing.
	static func seamHoleClaim(of declaration: DeclarationID, in world: some NodeRecordSources) -> NodeRecordClaim? {
		guard world.kind(of: declaration) == .hole else { return nil }
		var refusals = [NodeRecordRefusal]()
		let besideACycle = world.parents(of: declaration).contains { parent in
			world.edgeFacts(from: parent.parent).contains { world.isOnCycle($0.child) || $0.isCallEdge }
		}
		if besideACycle {
			refusals.append(.cycle)
		}
		// A hole reached through a wrapper is written as any other along one path; its places per path bind each wrapper's
		// payloads apart, which `placesOfHolesOnSeveralPaths` does not make.
		let route = routeFacts(of: declaration, in: world)
		if !route.isOnePath, route.passesAWrapper {
			refusals.append(.holeOnSeveralPaths)
		}
		return NodeRecordClaim(kind: .seamHole, discharges: [.renameOrHole], refusals: refusals)
	}

	/// Whether `declaration`, a hole, is reached along more than one path from the world's root: some node from it up to
	/// the root has more than one parent. A hole held in, or reached through, a lazy, erased or `@Sendable` wrapper is
	/// written as any other: its site's text declares the wrapper's function (`HoleSitePlaces.buildSiteCode`), and the
	/// payloads its route binds are places of the nodes on the route.
	static func isReachedAlongSeveralPaths(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		!routeFacts(of: declaration, in: world).isOnePath
	}

	/// Whether every node from `declaration`, a hole, up to the world's root has one parent, and whether the hole is held
	/// in, or a path to it passes, a wrapper but an `Instantiator`: an erased, lazy or `@Sendable` one, whose builder
	/// function binds the route's payloads apart. Along one path, such a hole is written as any other: its site's text
	/// declares the wrapper's function (`HoleSitePlaces.buildSiteCode`), and the payloads its route binds are places of the
	/// nodes on the route. A hole reached along several paths visits each node above it once.
	private static func routeFacts(of declaration: DeclarationID, in world: some NodeRecordSources) -> (isOnePath: Bool, passesAWrapper: Bool) {
		var passesAWrapper = world.property(of: declaration).map { !isPlain($0.propertyType) } ?? false
		var isOnePath = true
		var nodes = [declaration]
		var isVisited: Set<DeclarationID> = [declaration]
		while let node = nodes.popLast() {
			guard node != world.rootDeclaration else { continue }
			let parents = world.parents(of: node)
			if parents.count != 1 {
				isOnePath = false
			}
			for parent in parents where isVisited.insert(parent.parent).inserted {
				if parent.parent != world.rootDeclaration, world.isErased(parent.parent) || !isPlain(world.kind(of: parent.parent)) {
					passesAWrapper = true
				}
				nodes.append(parent.parent)
			}
		}
		return (isOnePath, passesAWrapper)
	}

	private static func isPlain(_ propertyType: Property.PropertyType) -> Bool {
		switch propertyType {
		case .constant, .instantiator:
			true
		case .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator, .lazilyInstantiated, .sendableLazilyInstantiated:
			false
		}
	}

	private static func isPlain(_ kind: TypeFactsKind) -> Bool {
		switch kind {
		case .constant, .instantiator:
			true
		case .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy, .alias, .hole:
			false
		}
	}

	/// The place of `declaration`, a hole: its site's code, as a seam's tree writes it (`HoleSitePlaces`), from the site and
	/// what the tree binds at its path, which `seamHoles` holds by path (`pathFacts(of:in:rootLazilyInstantiatedInstanceProperties:)`).
	/// The place is text, one alias record for the site and one for each payload bound before it, so it is held as a place,
	/// not as one `PlaceRecord`.
	static func seamHolePlace(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		rootLazilyInstantiatedInstanceProperties: Set<Property>,
	) -> GeneratedCode {
		let (sitePath, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, rootLazilyInstantiatedInstanceProperties: rootLazilyInstantiatedInstanceProperties)
		return seamHolePlace(of: declaration, in: world, seamHoles: seamHoles, at: sitePath, readingInstancesOf: lazilyInstantiatedInstanceProperties)
	}

	/// The place of `declaration`, a hole, at the site `sitePath`, reading `lazilyInstantiatedInstanceProperties` as the
	/// instances of the `LazilyInstantiated` properties the scopes above it hold: the place of one of its paths.
	static func seamHolePlace(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		at sitePath: [Property],
		readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>,
	) -> GeneratedCode {
		let carrierSite = seamHoles.carrierSite(at: sitePath)
		// A hole is a leaf its scope declares, built as its property (`TypeFactsDeclaration.init(leafOf:...)`). Only a seam's
		// own tree holds one, whose local functions are `@inline(never)` (`LocalFunctionInlining`), as the function a wrapper
		// that holds the hole is built around.
		return world.property(of: declaration).map { property in
			LocalFunctionInlining.$isNeverInlined.withValue(true) {
				HoleSitePlaces.place(
					of: property,
					at: seamHoles.site(at: sitePath),
					routeMembers: seamHoles.routeMembers(at: sitePath),
					functionName: nil,
					valuesBindings: carrierSite?.formations ?? [],
					carrierUse: carrierSite?.use,
					readingInstancesOf: lazilyInstantiatedInstanceProperties,
					loopBindsPayloads: false,
				)
			}
		} ?? .empty
	}

	/// The place of a node built on the route to a hole's place, `builtPlace`, after the payloads the seam's tree binds just
	/// before building it (`SeamHoles.valuesBindings(at:)`), each a place of its own, as a scope's place is written
	/// (`HoleSitePlaces.valuesBindingPlaces(of:readingInstancesOf:)`); `builtPlace` alone off every route.
	static func placeOnRouteToHole(
		_ builtPlace: GeneratedCode,
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		rootLazilyInstantiatedInstanceProperties: Set<Property>,
	) -> GeneratedCode {
		let (path, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, rootLazilyInstantiatedInstanceProperties: rootLazilyInstantiatedInstanceProperties)
		return placeOnRouteToHole(builtPlace, seamHoles: seamHoles, at: path, readingInstancesOf: lazilyInstantiatedInstanceProperties)
	}

	/// The place of a node built at `path`, after the payloads the seam's tree binds just before building it there, read
	/// with `lazilyInstantiatedInstanceProperties` as the instances the scopes above it hold: the place of one of its paths.
	static func placeOnRouteToHole(
		_ builtPlace: GeneratedCode,
		seamHoles: SeamHoles,
		at path: [Property],
		readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>,
	) -> GeneratedCode {
		guard let bindingPlaces = HoleSitePlaces.valuesBindingPlaces(of: seamHoles.valuesBindings(at: path), readingInstancesOf: lazilyInstantiatedInstanceProperties) else { return builtPlace }
		return .sequence(bindingPlaces + [builtPlace])
	}

	/// The member calls of builder structs the seam's tree makes at the top of `declaration`'s builder function, a
	/// `@Sendable` one on a route to a hole's place (`SeamHoles.memberCallsInsideFunction(at:)`), each a place of its own,
	/// the first statements of the function's body, as the tree writes them (`ScopeGenerator.memberCallPlaces`); empty off
	/// every such route.
	static func memberCallPlaces(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		rootLazilyInstantiatedInstanceProperties: Set<Property>,
	) -> [GeneratedCode] {
		guard seamHoles.makesMemberCallsInsideFunctions else { return [] }
		let (path, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, rootLazilyInstantiatedInstanceProperties: rootLazilyInstantiatedInstanceProperties)
		return memberCallPlaces(seamHoles: seamHoles, at: path, readingInstancesOf: lazilyInstantiatedInstanceProperties)
	}

	/// The same at `path`, read with `lazilyInstantiatedInstanceProperties` as the instances the scopes above hold: the
	/// member calls of one of the node's paths.
	static func memberCallPlaces(seamHoles: SeamHoles, at path: [Property], readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>) -> [GeneratedCode] {
		guard seamHoles.makesMemberCallsInsideFunctions else { return [] }
		return seamHoles.memberCallsInsideFunction(at: path).map { binding in
			let line = binding.line(readingInstancesOf: lazilyInstantiatedInstanceProperties)
			let record = AliasPlaceRecord(
				property: Property(label: binding.bindingName, typeDescription: binding.boundType),
				fulfillingProperty: nil,
				text: line,
				reads: binding.reads(readingInstancesOf: lazilyInstantiatedInstanceProperties),
			)
			return .indented(.place(PlacePlan(code: .text("\(line)\n"), record: .alias(record))), by: ScopeGenerator.standardIndent)
		}
	}

	/// The properties from the world's root to `declaration`'s, by each node's first parent, and what the scope that builds
	/// it holds only as the instance of a `LazilyInstantiated`: each scope on the path hides what its declarations shadow and
	/// adds what it declares lazily, as a scope's generator hands its children (`ScopeGeneratorUnderConstruction`'s
	/// `childLazilyInstantiatedInstanceProperties`). A hole reached along several paths, and each node on its routes, is
	/// placed once for each path (`NodeRecords+SeamHolePaths.swift`), since the names a route binds follow its path; any
	/// other node binds nothing, so the first path the world reaches it by is read, and no other is walked.
	private static func pathFacts(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		rootLazilyInstantiatedInstanceProperties: Set<Property>,
	) -> (path: [Property], lazilyInstantiatedInstanceProperties: Set<Property>) {
		var path = [Property]()
		var scopesAbove = [DeclarationID]()
		var node = declaration
		while node != world.rootDeclaration, let property = world.property(of: node), let parent = world.parents(of: node).first {
			path.append(property)
			node = parent.parent
			scopesAbove.append(node)
		}
		var lazilyInstantiatedInstanceProperties = rootLazilyInstantiatedInstanceProperties
		for scopeNode in scopesAbove.reversed() {
			lazilyInstantiatedInstanceProperties = Self.lazilyInstantiatedInstanceProperties(handedBy: world.scope(of: scopeNode), holding: lazilyInstantiatedInstanceProperties)
		}
		return (path.reversed(), lazilyInstantiatedInstanceProperties)
	}

	/// What `scope` hands its children as the instances of `LazilyInstantiated` properties, where the scopes above it hand
	/// it `instanceProperties`: it hides what its declarations shadow and adds what it declares lazily.
	static func lazilyInstantiatedInstanceProperties(handedBy scope: ConstructionScope, holding instanceProperties: Set<Property>) -> Set<Property> {
		instanceProperties
			.filter { !scope.declaredLabels.contains($0.label) }
			.union(scope.declaredLazilyInstantiatedInstanceProperties)
	}
}

extension NodeRecords {
	/// The label of each hole of `world` that its root reaches along more than one route of calls, but those in
	/// `placedPerPath`, sorted: empty wherever node records accept the world, which places a hole on several paths once for
	/// each path (`placesOfHolesOnSeveralPaths`) or refuses it (`NodeRecordRefusal.holeOnSeveralPaths`). A hole's leaf
	/// reads nothing (`TypeFactsDeclaration.Leaf.hole`), so one variant of it, or of a node above it, could stand for routes
	/// whose places hand its fill different forms; a single route, or a place for each, is what lets the hole's records
	/// stand for its places. A test checks it of every world node records accept (`NodeRecordsObservation`).
	static func holesReachedOnSeveralRoutes(in world: some NodeRecordSources, placedPerPath: Set<DeclarationID>) -> [String] {
		// Each variant's count of calls into it, and one caller: a variant is reached on one route where it and every
		// variant above it is called once.
		var callCounts = [Int](repeating: 0, count: world.variantCount)
		var callers = [VariantID](repeating: -1, count: world.variantCount)
		for caller in 0..<VariantID(world.variantCount) {
			for callee in world.calls(of: caller) {
				callCounts[Int(callee)] += 1
				callers[Int(callee)] = caller
			}
		}
		// A member of a loop of builders made again calls the one function its parent's body declares for it, so a variant a
		// call already reaches is reached on no other route by being made again.
		let isCalled = callCounts.map { $0 > 0 }
		for caller in 0..<VariantID(world.variantCount) {
			for callee in world.madeAgainCalls(of: caller) where !isCalled[Int(callee)] {
				callCounts[Int(callee)] += 1
				callers[Int(callee)] = caller
			}
		}
		let root = world.rootVariant(0)
		return (0..<VariantID(world.variantCount)).filter { variant in
			guard world.kind(of: world.declaration(of: variant)) == .hole, !placedPerPath.contains(world.declaration(of: variant)) else { return false }
			// At most one step a variant: a cycle of variants each called once is reached from no root.
			var node = variant
			for _ in 0..<world.variantCount where node != root && node >= 0 && callCounts[Int(node)] == 1 {
				node = callers[Int(node)]
			}
			return node != root
		}.compactMap { world.property(of: world.declaration(of: $0))?.label }.sorted()
	}
}

/// How a seam's own tree binds the payloads of the members of its loops of builders (`ScopeGenerator`'s
/// `valuesBindingPlacesByLoop`): every member's before the loop's first member, since any member's function can call
/// another's, which reads that member's payload; and in one box where two or more are boxed and no member's function is
/// `@Sendable` (`ScopeGenerator.loopBoxes`), each member's function then first unboxing its own.
struct SeamLoopPayloads {
	/// The places each body writes before an entry, by the body's variant and the entry's index: those of a loop whose
	/// first member the entry is.
	var placesBeforeEntry = [VariantID: [Int: [GeneratedCode]]]()
	/// The places that open a boxed member's function, which unbox its payloads under their names.
	var unboxingPlacesByMember = [VariantID: [GeneratedCode]]()
	/// The members whose payloads a body binds before their loop's first member rather than before their own places.
	var hoistedMembers = Set<VariantID>()
	/// The members of boxed loops, none of whose functions may be `@Sendable`.
	var boxedMembers = Set<VariantID>()
	/// The class of each box, by its name, which the seam declares beside its initializers.
	var loopLevelsTypes = [String: String]()
}

extension NodeRecords {
	/// The payloads of the loops of builders of `world`, a seam's own, whose bodies are `bodies`' variants, as the seam's
	/// tree binds them (`SeamLoopPayloads`). A box is named after its first member's builder function (`functionName`), as
	/// `claimingName` names it, as the tree's allocator does (`LoopMemberNames`), or the world is refused where it returns
	/// `nil`.
	/// - Throws: `NodeRecordRefusal.builderLoopBoxed` where the tree binds them in a way these records do not: a box whose
	///   name another name in scope takes, a boxed loop whose first member is a call that closes a cycle, a member
	///   unboxed in two bodies, or a member built in its loop under one parent and outside it under another.
	static func seamLoopPayloads(
		in world: some NodeRecordSources,
		bodies: [VariantID],
		entries: [[BodyEntry]],
		seamHoles: SeamHoles,
		rootLazilyInstantiatedInstanceProperties: Set<Property>,
		functionName: (VariantID) -> String,
		claimingName: (String) -> String?,
	) throws(NodeRecordRefusal) -> SeamLoopPayloads {
		var payloads = SeamLoopPayloads()
		for parent in bodies {
			var loopByMember = [DeclarationID: Int32]()
			for edge in world.edgeFacts(from: world.declaration(of: parent)) where edge.loop >= 0 && world.kind(of: edge.child) != .alias {
				loopByMember[edge.child] = edge.loop
			}
			guard !loopByMember.isEmpty else { continue }
			// Each loop's members in the order the body builds them, a call that closes a cycle included.
			var loops = [Int32]()
			var membersByLoop = [Int32: [(entryIndex: Int, declaration: DeclarationID, member: VariantID?)]]()
			for (entryIndex, entry) in entries[Int(parent)].enumerated() {
				let (declaration, member): (DeclarationID, VariantID?) = switch entry {
				case let .place(callee): (world.declaration(of: callee), callee)
				case let .closer(closingOn: _, building: builtDeclaration): (builtDeclaration, nil)
				}
				guard let loop = loopByMember[declaration] else { continue }
				if membersByLoop[loop] == nil {
					loops.append(loop)
				}
				membersByLoop[loop, default: []].append((entryIndex, declaration, member))
			}
			for loop in loops {
				let members = membersByLoop[loop, default: []]
				let bindings = members.compactMap(\.member).map { member in
					let (path, instances) = pathFacts(of: world.declaration(of: member), in: world, rootLazilyInstantiatedInstanceProperties: rootLazilyInstantiatedInstanceProperties)
					return (member: member, bindings: seamHoles.valuesBindings(at: path), instances: instances)
				}
				guard let first = members.first, bindings.contains(where: { !$0.bindings.isEmpty }) else { continue }
				for member in members.compactMap(\.member) {
					// A member's place is shared by every parent that builds it, so it leaves its payloads to its loop only where
					// every parent builds it in a loop. A member another parent builds outside a loop is shared apart, which
					// `checkMakesNoLoopMemberAgain` refuses first, so no test reaches this refusal.
					let declaration = world.declaration(of: member)
					guard world.parents(of: declaration).allSatisfy({ parent in world.edgeFacts(from: parent.parent).contains { $0.child == declaration && $0.loop >= 0 } }) else { throw .builderLoopBoxed }
					payloads.hoistedMembers.insert(member)
				}
				// The box's class holds the bindings in the order the parent declares its members, as the tree's does
				// (`ScopeGenerator.loopBoxes`); its arguments follow the order the body builds them in.
				let boxedBindings = world.edgeFacts(from: world.declaration(of: parent)).filter { $0.loop == loop && world.kind(of: $0.child) != .alias }.flatMap { edge in
					seamHoles.valuesBindings(at: pathFacts(of: edge.child, in: world, rootLazilyInstantiatedInstanceProperties: rootLazilyInstantiatedInstanceProperties).path).filter { $0.formsRunAfter == nil }
				}
				let isBoxed = seamHoles.holdsLoopPayloadsInBoxes && boxedBindings.count > 1 && !members.contains { buildsInSendableFunction($0.declaration, in: world) }
				guard isBoxed else {
					payloads.placesBeforeEntry[parent, default: [:]][first.entryIndex] = bindings.flatMap { HoleSitePlaces.valuesBindingPlaces(of: $0.bindings, readingInstancesOf: $0.instances, bindsLoopPayloads: true) ?? [] }
					continue
				}
				guard let firstMember = first.member, let name = claimingName(ReservedName.loopLevelsName(of: functionName(firstMember))) else { throw .builderLoopBoxed }
				let type = LoopLevelsType(holding: boxedBindings)
				if payloads.loopLevelsTypes[type.name] == nil {
					payloads.loopLevelsTypes[type.name] = type.declaration
				}
				var places = [GeneratedCode]()
				var arguments = [String]()
				var reads = [PlaceRead]()
				for (member, memberBindings, instances) in bindings {
					places += HoleSitePlaces.valuesBindingPlaces(of: memberBindings.filter { $0.formsRunAfter != nil }, readingInstancesOf: instances, bindsLoopPayloads: true) ?? []
					let boxed = memberBindings.filter { $0.formsRunAfter == nil }
					for binding in boxed {
						arguments.append("\(binding.bindingName): \(binding.expression(readingInstancesOf: instances))")
						reads += binding.reads(readingInstancesOf: instances)
					}
					payloads.boxedMembers.insert(member)
					guard !boxed.isEmpty else { continue }
					guard payloads.unboxingPlacesByMember[member] == nil else { throw .builderLoopBoxed }
					payloads.unboxingPlacesByMember[member] = boxed.map { LoopLevelsType.unboxingPlace(of: $0.bindingName, boundType: $0.boundType, from: name) }
				}
				places.append(LoopLevelsType.place(named: name, ofType: type.name, arguments: arguments, reads: reads))
				payloads.placesBeforeEntry[parent, default: [:]][first.entryIndex] = places
			}
		}
		return payloads
	}
}
