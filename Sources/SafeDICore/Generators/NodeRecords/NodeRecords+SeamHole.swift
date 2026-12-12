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
	/// node's, so it discharges the refusal of a hole (`renameOrHole`). A hole beside a sibling on a cycle is laid out:
	/// its place is its own node's, which no cycle-closing scope beneath the sibling refers to. A hole beside a seam
	/// call on a cycle is laid out too: each call of the cycle's function binds the members its edge reaches and passes
	/// them (`SeamHoles.valuesBindings(onEdgeFrom:to:)`). One the tree reaches along more than one path has a place for each path (`NodeRecords+SeamHolePaths.swift`), each made from the
	/// payloads bound along its own path, a wrapper's among them, and a cycle's function on each path that enters it. A
	/// hole is never a member of a loop of builders: it receives nothing.
	static func seamHoleClaim(of declaration: DeclarationID, in world: some NodeRecordSources) -> NodeRecordClaim? {
		guard world.kind(of: declaration) == .hole else { return nil }
		return NodeRecordClaim(kind: .seamHole, discharges: [.renameOrHole], refusals: [])
	}

	/// The place of `declaration`, a hole: its site's code, as a seam's tree writes it (`HoleSitePlaces`), from the site and
	/// what the tree binds at its path, which `seamHoles` holds by path (`pathFacts(of:in:heldInstanceProperties:)`).
	/// The place is text, one alias record for the site and one for each payload bound before it, so it is held as a place,
	/// not as one `PlaceRecord`.
	static func seamHolePlace(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> GeneratedCode {
		let (sitePath, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, heldInstanceProperties: heldInstanceProperties)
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
		// A hole is a leaf its scope declares, built as its property (`TypeFactsDeclaration.init(leafOf:...)`), in a seam's
		// own tree or a public mock's. The function a wrapper that holds the hole is built around is `@inline(never)` as the
		// tree's other local functions are (`LocalFunctionInlining`): in a seam's tree, which `init(world:...)` marks so, and
		// not in a public mock's, as the walk writes it.
		return world.property(of: declaration).map { property in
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
		heldInstanceProperties: HeldInstanceProperties,
	) -> GeneratedCode {
		let (path, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, heldInstanceProperties: heldInstanceProperties)
		return placeOnRouteToHole(builtPlace, seamHoles: seamHoles, at: path, readingInstancesOf: lazilyInstantiatedInstanceProperties)
	}

	/// The payloads the seam's tree binds just before building `declaration` on its route to a hole's place, each a place
	/// of its own (`placeOnRouteToHole(_:of:in:seamHoles:heldInstanceProperties:)` without the node's own place): a mock's
	/// body writes them before the node's place, which it may replace with the node's record alone
	/// (`mockPlace(_:record:of:builtBy:in:slots:)`).
	static func payloadPlacesOnRouteToHole(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> (_ namesReadApart: [Property: String]) -> [GeneratedCode] {
		let (path, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, heldInstanceProperties: heldInstanceProperties)
		return { namesReadApart in payloadPlacesOnRouteToHole(seamHoles: seamHoles, at: path, readingInstancesOf: lazilyInstantiatedInstanceProperties, namesReadApart: namesReadApart) }
	}

	/// The payloads the seam's tree binds just before building `declaration` in `parent`'s body, each a place of its own: a
	/// node two parents build reads, before its one shared place, the struct of the parent's own level, which the path through
	/// that parent names.
	static func payloadPlacesOnEdge(
		to declaration: DeclarationID,
		from parent: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
		namesReadApart: [Property: String],
	) -> [GeneratedCode] {
		let (path, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, under: parent, in: world, heldInstanceProperties: heldInstanceProperties)
		return payloadPlacesOnRouteToHole(seamHoles: seamHoles, at: path, readingInstancesOf: lazilyInstantiatedInstanceProperties, namesReadApart: namesReadApart)
	}

	/// The same at `path`, read with `lazilyInstantiatedInstanceProperties` as the instances the scopes above hold: the
	/// payloads bound before the node's place on one of its paths (`PlaceOnPath.payloadsBefore`), each field read by the name
	/// apart the parent's body passes its construction (`namesReadApart`).
	static func payloadPlacesOnRouteToHole(seamHoles: SeamHoles, at path: [Property], readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>, namesReadApart: [Property: String]) -> [GeneratedCode] {
		HoleSitePlaces.valuesBindingPlaces(of: seamHoles.valuesBindings(at: path), readingInstancesOf: lazilyInstantiatedInstanceProperties, namesReadApart: namesReadApart) ?? []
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
	/// every such route. A node more than one parent builds, whose member calls read a struct some of its places do not
	/// have in scope, or whose parents' routes read the structs of other levels, reads the struct each parent's body binds
	/// before its one shared place instead
	/// (`memberLevelPlacesOnEdge(to:from:in:seamHoles:heldInstanceProperties:)`), and `readsLevelsWrittenByEachParent` says so.
	/// - Throws: `NodeRecordRefusal.fillHoldsCall` where such a node's member calls hand their case values, which differ
	///   from level to level, or where its parents' routes read the structs of other levels and one of them binds other
	///   names.
	static func memberCallPlaces(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
		leavingOut namesLeftUnread: Set<String> = [],
	) throws(NodeRecordRefusal) -> (places: [GeneratedCode], readsLevelsWrittenByEachParent: Bool) {
		guard seamHoles.makesMemberCallsInsideFunctions else { return ([], false) }
		let (path, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, heldInstanceProperties: heldInstanceProperties)
		let bindings = seamHoles.memberCallsInsideFunction(at: path).filter { !namesLeftUnread.contains($0.bindingName) }
		let parents = Set(world.parents(of: declaration).map(\.parent))
		guard parents.count > 1, !bindings.isEmpty else {
			return (memberCallPlaces(seamHoles: seamHoles, at: path, readingInstancesOf: lazilyInstantiatedInstanceProperties, leavingOut: namesLeftUnread), false)
		}
		// The binding names and lines of each parent's route: a route that binds the same names reads the struct of its own
		// level, which can be another level's than the first route's even where both are bound above every place, as a fill
		// that each of two fills re-enters reads the level of the fill it is built in. A route that binds none of them, as a
		// cycle's, reads nothing here.
		let names = bindings.map(\.bindingName)
		let lines = bindings.map { $0.line(readingInstancesOf: lazilyInstantiatedInstanceProperties) }
		let parentRoutes = parents.map { parent in
			let (parentPath, parentInstances) = pathFacts(of: declaration, under: parent, in: world, heldInstanceProperties: heldInstanceProperties)
			let parentBindings = seamHoles.memberCallsInsideFunction(at: parentPath)
			return (names: parentBindings.map(\.bindingName), lines: parentBindings.map { $0.line(readingInstancesOf: parentInstances) })
		}
		let routesReadOtherStructs = parentRoutes.contains { $0.names == names && $0.lines != lines }
		guard routesReadOtherStructs || !readsStructsBoundAboveEveryPlace(of: declaration, bindings: bindings, path: segments(above: declaration, through: [], in: world), in: world, seamHoles: seamHoles) else {
			// Every route reads the structs the first route reads, bound above every place: the one shared place makes the
			// member calls of the first route.
			return (memberCallPlaces(seamHoles: seamHoles, at: path, readingInstancesOf: lazilyInstantiatedInstanceProperties, leavingOut: namesLeftUnread), false)
		}
		// Each parent binds the struct its own route reads before the shared place (`memberLevelPlacesOnEdge`), which a route
		// that binds other names than the first route's does not: 2.4.6 places the node once for each route there.
		guard !routesReadOtherStructs || parentRoutes.allSatisfy({ $0.names == names }) else { throw .fillHoldsCall }
		// Every struct of one level of the `@Sendable` family is the same to the member calls made on it, whatever route
		// reached it: its cases carry no values. A member that hands values reads them as its own route binds them.
		guard bindings.allSatisfy({ $0.fields.isEmpty && $0.carrierUse == nil && $0.formsRunAfter == nil && !$0.isLetChild }) else { throw .fillHoldsCall }
		let namesBoundHere = Set(bindings.map(\.bindingName))
		let places = bindings.map { binding in
			let parentName = namesBoundHere.contains(binding.memberCall.parentName) ? binding.memberCall.parentName : levelName(readBy: binding.bindingName)
			// The struct of the case's values is spelled `.init()`, since each parent's level declares its own.
			let line = "let \(binding.bindingName) = \(parentName).\(binding.memberCall.caseName)(.init())"
			let record = AliasPlaceRecord(
				property: Property(label: binding.bindingName, typeDescription: binding.boundType),
				fulfillingProperty: nil,
				text: line,
				reads: [PlaceRead(argumentLabel: parentName, label: parentName, property: Property(label: parentName, typeDescription: .simple(name: parentName)), source: .binding(label: parentName))],
			)
			return GeneratedCode.indented(.place(PlacePlan(code: .text("\(line)\n"), record: .alias(record))), by: ScopeGenerator.standardIndent)
		}
		return (places, true)
	}

	/// Whether `declaration` is built in a `@Sendable` function of a public mock that more than one parent calls: the mock
	/// declares the function once, at the top of its body, so where a hole beneath it is reached along several paths, its
	/// member calls read the struct each parent binds before its place (`memberCallPlaces(of:in:seamHoles:heldInstanceProperties:)`)
	/// rather than the struct of the first path's place, which the other paths' calls do not hand it. A node on a cycle is
	/// placed on each path, as its cycle's functions are handed the struct of each route
	/// (`settleMockRoutes(of:leavingOut:in:slots:seamHoles:heldInstanceProperties:)`), or refused where they are not
	/// (`checkPublicMockHolesBeneathEnteredPlaces(in:slots:seamHoles:heldInstanceProperties:)`).
	static func isOneSendableFunctionOfEveryPath(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		world.mockRootNames.publicMock != nil && !world.hasExactlyOneParent(declaration) && !world.isOnCycle(declaration) && isBuiltInSendableFunction(declaration, in: world)
	}

	/// The member calls of builder structs at the top of `declaration`'s `@Sendable` function, where its parents enter it by
	/// routes of their own (`settleMockRoutes(of:leavingOut:in:slots:seamHoles:heldInstanceProperties:)`): each call that reads a
	/// struct of the route is made with the closure the function is handed, and every other is made on the struct a call
	/// before it binds; `nil` where the function reads no closure of `routeParameters`, its parameters. A struct no call
	/// reads once the closures are handed (`namesLeftUnread`) is bound nowhere.
	static func memberCallPlacesReadingRoutes(
		of declaration: DeclarationID,
		handedAs routeParameters: [MockRouteParameter],
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
		leavingOut namesLeftUnread: Set<String>,
	) -> [GeneratedCode]? {
		guard routeParameters.contains(where: { $0.readBy == declaration }) else { return nil }
		let bindings = seamHoles.memberCallsInsideFunction(at: pathFacts(of: declaration, in: world, heldInstanceProperties: heldInstanceProperties).path).filter { !namesLeftUnread.contains($0.bindingName) }
		let namesBoundHere = Set(bindings.map(\.bindingName))
		return bindings.map { binding in
			let readsStructBoundHere = namesBoundHere.contains(binding.memberCall.parentName)
			let line = readsStructBoundHere
				? "let \(binding.bindingName) = \(binding.memberCall.parentName).\(binding.memberCall.caseName)(.init())"
				: "let \(binding.bindingName) = \(binding.bindingName)_route()"
			// The closure is a parameter of the function, which every call hands, so the text reads no declaration.
			let record = AliasPlaceRecord(
				property: Property(label: binding.bindingName, typeDescription: binding.boundType),
				fulfillingProperty: nil,
				text: line,
				reads: readsStructBoundHere ? [bindingRead(of: binding.memberCall.parentName)] : [],
			)
			return GeneratedCode.indented(.place(PlacePlan(code: .text("\(line)\n"), record: .alias(record))), by: ScopeGenerator.standardIndent)
		}
	}

	/// The places `parent`'s body writes before the one shared place of `declaration`, a node whose member calls read the
	/// structs each parent binds (`memberCallPlaces(of:in:seamHoles:heldInstanceProperties:)`): for each struct they read,
	/// the struct of the same level that the route through `parent` reads (`memberCallsReadingStructsOfRoute(to:from:in:seamHoles:heldInstanceProperties:)`).
	static func memberLevelPlacesOnEdge(
		to declaration: DeclarationID,
		from parent: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> [GeneratedCode] {
		let routePath = pathFacts(of: declaration, under: parent, in: world, heldInstanceProperties: heldInstanceProperties).path
		return memberCallsReadingStructsOfRoute(to: declaration, from: parent, in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties).map { binding in
			let levelName = levelName(readBy: binding.bindingName)
			let parentName = binding.memberCall.parentName
			let line = "let \(levelName) = \(parentName)"
			let record = AliasPlaceRecord(
				property: Property(label: levelName, typeDescription: structType(named: parentName, along: routePath, seamHoles: seamHoles)),
				fulfillingProperty: nil,
				text: line,
				reads: [bindingRead(of: parentName)],
			)
			return GeneratedCode.place(PlacePlan(code: .text("\(line)\n"), record: .alias(record)))
		}
	}

	/// The member calls at the top of `declaration`'s `@Sendable` function on a route to a hole's place that read a struct
	/// the function does not bind itself, as the route through `parent`, then through each node's first parent, makes them.
	/// Each struct they read is the struct of the level that holds `declaration`'s case: `parent`'s own, which the member
	/// call at the top of `parent`'s function binds, or, where `parent` fulfills a seam's builder, that builder's, which the
	/// call of the builder binds before it builds `parent`. Either is bound in the function of a node every path from the
	/// root to `parent` passes through, so every place of `parent` has it in scope, whichever route reaches it.
	private static func memberCallsReadingStructsOfRoute(
		to declaration: DeclarationID,
		from parent: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> [SeamHoles.ValuesBinding] {
		memberCallsReadingStructsOfRoute(to: declaration, through: [parent], in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)
	}

	/// `memberCallsReadingStructsOfRoute(to:from:in:seamHoles:heldInstanceProperties:)` along `parents`, `declaration`'s
	/// parent first.
	private static func memberCallsReadingStructsOfRoute(
		to declaration: DeclarationID,
		through parents: [DeclarationID],
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> [SeamHoles.ValuesBinding] {
		let bindings = seamHoles.memberCallsInsideFunction(at: pathFacts(of: declaration, through: parents, in: world, heldInstanceProperties: heldInstanceProperties).path)
		let namesBoundHere = Set(bindings.map(\.bindingName))
		return bindings.filter { !namesBoundHere.contains($0.memberCall.parentName) }
	}

	/// A read of the binding or parameter `name`, as a place that reads a struct of a hole's route spells it.
	private static func bindingRead(of name: String) -> PlaceRead {
		PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: .simple(name: name)), source: .binding(label: name))
	}

	/// The nodes that take the places a public mock's cycles enter whose functions may be handed closures of their routes
	/// (`MockRouteNodes`): each node from 1 that takes them, with the member calls at the top of its function. None where
	/// the world is no public mock's, no function takes the places, or the tree makes no member call inside a function.
	static func mockRouteNodes(
		in world: some NodeRecordSources & NodeRecordMockLoopFacts,
		slots: MockEnteredSlots,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> MockRouteNodes {
		guard world.mockRootNames.publicMock != nil, slots.handsPlacesToSendableFunction, seamHoles.makesMemberCallsInsideFunctions else { return MockRouteNodes(nodes: []) }
		var nodes = [MockRouteNodes.Node]()
		for node in 1..<Int32(world.declarationCount) where takesMockEnteredPlaces(node, in: slots) {
			nodes.append(MockRouteNodes.Node(declaration: node, bindings: seamHoles.memberCallsInsideFunction(at: pathFacts(of: node, in: world, heldInstanceProperties: heldInstanceProperties).path)))
		}
		return MockRouteNodes(nodes: nodes)
	}

	/// Finds the closures of `routeNode`'s routes with the structs `namesLeftUnread` left out of its function: the closures
	/// the `@Sendable` function of a node that takes the places a public mock's cycles enter
	/// (`MockEnteredSlots.handsPlacesToSendableFunction`) is handed, where its member calls on a route to a hole's place
	/// (`SeamHoles.memberCallsInsideFunction(at:)`) read structs of the routes of more than one parent that enters it
	/// (`MockRouteParameter`): the function is declared once, at the top of the mock's body, so it cannot read the struct
	/// each such parent's place binds, and reads the one its caller hands it instead. Each node of the node's own cycle
	/// that takes the places and hands them on to such a node takes them too, and hands on the ones it was handed
	/// (`MockRouteNodes.Climb.handingOn`). A parent off that cycle, which builds the node again beneath it as the walk
	/// does, enters it, whether or not its function takes the places, and hands a closure that makes the member calls the
	/// functions between would make, payloads and edges' bindings included, on its own route's struct. A node left out, as
	/// where one parent enters one of the functions twice, keeps reading the struct of its first route, and the walk refuses
	/// a hole beneath it (`checkPublicMockHolesBeneathEnteredPlaces(in:slots:seamHoles:heldInstanceProperties:)`). A route
	/// whose member call takes values, which a parent on the node's own cycle then makes on its edge into the node, is
	/// carried by no closure yet, so the node's one function would read the struct of the first route on every route where
	/// 2.4.5 reads each route's own: the world is refused there (`MockRoutes.routesAMemberCallTakingValues`), a deliberate
	/// gap until the closures carry such a struct. The climb from the node, and each entry's bindings, are found the first
	/// time the node's member calls read a struct of its routes, and kept for every round after.
	static func settleMockRoutes(
		of routeNode: inout MockRouteNodes.Node,
		leavingOut namesLeftUnread: Set<String>,
		in world: some NodeRecordSources & NodeRecordMockLoopFacts,
		slots: MockEnteredSlots,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) {
		routeNode.parameters = []
		routeNode.functionsHandedParameters = []
		routeNode.routesAMemberCallTakingValues = false
		let node = routeNode.declaration
		let bindings = routeNode.bindings.filter { !namesLeftUnread.contains($0.bindingName) }
		GenerationWork.record(routeNode.bindings.count, by: .routingHoleBuildersThroughCycleFunctions)
		let namesBoundHere = Set(bindings.map(\.bindingName))
		// Every struct of one level of the `@Sendable` family is the same to the member calls made on it, whatever route
		// reached it: its cases carry no values (`memberCallPlaces(of:in:seamHoles:heldInstanceProperties:)`).
		guard bindings.contains(where: { !namesBoundHere.contains($0.memberCall.parentName) }), bindings.allSatisfy({ $0.fields.isEmpty && $0.carrierUse == nil && $0.formsRunAfter == nil && !$0.isLetChild }) else { return }
		let climb = routeNode.climb ?? mockRouteClimb(from: node, in: world, slots: slots, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)
		routeNode.climb = climb
		guard climb.entries.count > 1 else { return }
		// The member calls whose struct the node does not bind itself, which each route's closure makes.
		let routedBindings = bindings.filter { !namesBoundHere.contains($0.memberCall.parentName) }
		var valueByEntryByBinding = [[MockRouteEntry: ValuePath]](repeating: [:], count: routedBindings.count)
		var namesReadByBinding = [Set<String>](repeating: [], count: routedBindings.count)
		var readsStructsOfItsRoute = true
		// Whether a member call a closure would make takes values, which the parent that makes it cannot spell.
		var routeTakesValues = false
		for (entry, routePath, definitions) in climb.entries {
			GenerationWork.record(routedBindings.count, by: .routingHoleBuildersThroughCycleFunctions)
			for (index, binding) in routedBindings.enumerated() {
				// The struct is read as the route's binding of it declares it, and the struct of the case's values is spelled
				// `.init()`, since each route's level declares its own. A route whose walk binds no struct of the node's
				// name builds no place of the node the binding is read for.
				guard definitions[binding.bindingName] != nil else {
					readsStructsOfItsRoute = false
					continue
				}
				var remaining = definitions
				var structName = binding.bindingName
				var memberCalls = ""
				// Each member call the closure makes takes the values `.init()` spells: none of a field, a carrier or a form.
				while let bindingOnRoute = remaining.removeValue(forKey: structName) {
					routeTakesValues = routeTakesValues || !bindingOnRoute.fields.isEmpty || bindingOnRoute.carrierUse != nil || bindingOnRoute.formsRunAfter != nil || bindingOnRoute.isLetChild
					memberCalls = ".\(bindingOnRoute.memberCall.caseName)(.init())" + memberCalls
					structName = bindingOnRoute.memberCall.parentName
				}
				let structType = structType(named: structName, along: routePath, seamHoles: seamHoles)
				let structRead = PlaceRead(argumentLabel: structName, label: structName, property: Property(label: structName, typeDescription: structType), source: .binding(label: structName))
				namesReadByBinding[index].insert(structName)
				valueByEntryByBinding[index][entry] = ValuePath.spliced([.text("{ "), .value(.read(structRead)), .text("\(memberCalls) }")])
			}
		}
		// Parents whose routes bind one struct, above every place of the node, hand it nothing: it reads that struct.
		guard readsStructsOfItsRoute, !routedBindings.isEmpty, valueByEntryByBinding.allSatisfy({ valueByEntry in valueByEntry.count == climb.entries.count && Set(valueByEntry.values).count > 1 }) else { return }
		// Routes that read structs of their own, one of which a member call that takes values makes, as a sibling built
		// before it hands its member call: no closure carries that struct yet. Where a function that two parents on the
		// node's cycle enter makes that call on its edge into the node, the call places the node on one route and closes a
		// cycle on its place on another, where the one function would build the first route's struct again: the world is
		// refused.
		guard !routeTakesValues else {
			routeNode.routesAMemberCallTakingValues = makesMemberCallTakingValuesInFunctionOfTwoParents(into: node, in: world, slots: slots, seamHoles: seamHoles)
			return
		}
		routeNode.functionsHandedParameters = climb.handingOn
		routeNode.parameters = routedBindings.indices.map { index in
			let binding = routedBindings[index]
			return MockRouteParameter(
				name: "\(binding.bindingName)_route",
				boundName: binding.bindingName,
				type: MockLowering.closureTaken(forAutoclosureReturning: binding.boundType, isSendable: true),
				readBy: node,
				valueByEntry: valueByEntryByBinding[index],
				namesRead: namesReadByBinding[index],
			)
		}
	}

	/// The functions that hand the places on to `node`, each with the parents from the node's up to it, and the parents
	/// outside them, each of which enters one of them, with the parents from the node's up to it, and each entry's route's
	/// path and the bindings made on it (`MockRouteNodes.Climb`).
	private static func mockRouteClimb(
		from node: DeclarationID,
		in world: some NodeRecordSources & NodeRecordMockLoopFacts,
		slots: MockEnteredSlots,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> MockRouteNodes.Climb {
		var handingOn = [node]
		var routeByFunction: [DeclarationID: [DeclarationID]] = [node: []]
		var entries = [(entry: MockRouteEntry, route: [DeclarationID])]()
		var pending = [node]
		// Whether the node is entered only through these functions, each parent outside them entering one of them once.
		var entersOnlyTheNode = true
		while let visited = pending.popLast() {
			let route = routeByFunction[visited, default: []]
			for parent in world.parents(of: visited).map(\.parent) {
				// A parent the node reaches, one of its own cycle's, may have the node's place above it, so it hands on what it
				// was handed; a parent the node never reaches builds the node again beneath it, as the walk does, so it enters
				// the node's route, whether or not its function takes the places.
				let isReachedByNode = world.isOnCycle(node) && world.component(of: parent) == world.component(of: node)
				if isReachedByNode, takesMockEnteredPlaces(parent, in: slots) {
					guard !handingOn.contains(parent) else { continue }
					handingOn.append(parent)
					routeByFunction[parent] = route + [parent]
					pending.append(parent)
				} else {
					// A parent outside the places that reads its configuration of them, or that enters one of the functions twice,
					// which would hand each the struct of its route to the node, is no entry of its own route; and neither is a
					// parent the node reaches whose function takes no places, which could not hand them on, nor the mock's own
					// body where it enters two of the functions, whose calls of them the walk lays out apart.
					guard !isReachedByNode, takesMockEnteredPlaces(parent, in: slots) || !readsConfigurationOfEnteredPlaces(parent, slots: slots), !entries.contains(where: { $0.entry == MockRouteEntry(parent: parent, entered: visited) || parent == world.rootDeclaration && $0.entry.parent == parent }) else {
						entersOnlyTheNode = false
						continue
					}
					entries.append((MockRouteEntry(parent: parent, entered: visited), route + [parent]))
				}
			}
		}
		GenerationWork.record(handingOn.count + entries.count, by: .routingHoleBuildersThroughCycleFunctions)
		// Each entry's route and the bindings made on it, which no struct left unread changes; none where the node is entered
		// other than through these functions, or by one route alone.
		var routedEntries = [(entry: MockRouteEntry, routePath: [Property], definitions: [String: SeamHoles.ValuesBinding])]()
		if entersOnlyTheNode, entries.count > 1 {
			for (entry, route) in entries {
				let definitions = bindingsMadeOnRoute(to: node, through: route, in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)
				GenerationWork.record(definitions.count, by: .routingHoleBuildersThroughCycleFunctions)
				routedEntries.append((entry, pathFacts(of: node, through: route, in: world, heldInstanceProperties: heldInstanceProperties).path, definitions))
			}
		}
		return MockRouteNodes.Climb(handingOn: handingOn, entries: routedEntries)
	}

	/// Whether a parent on `node`'s cycle that takes the places, and that two parents enter, makes on its edge into `node` a
	/// member call that takes values (`settleMockRoutes(of:leavingOut:in:slots:seamHoles:heldInstanceProperties:)`).
	private static func makesMemberCallTakingValuesInFunctionOfTwoParents(
		into node: DeclarationID,
		in world: some NodeRecordSources & NodeRecordMockLoopFacts,
		slots: MockEnteredSlots,
		seamHoles: SeamHoles,
	) -> Bool {
		guard let property = world.property(of: node) else { return false }
		return world.parents(of: node).contains { parent in
			world.component(of: parent.parent) == world.component(of: node)
				&& takesMockEnteredPlaces(parent.parent, in: slots)
				&& Set(world.parents(of: parent.parent).map(\.parent)).count > 1
				&& seamHoles.valuesBindings(onEdgeFrom: world.property(of: parent.parent), to: property).contains { !$0.fields.isEmpty }
		}
	}

	/// The bindings of structs of a hole's route the walk makes between the parent that enters the route `route` (its last)
	/// and `node`'s function, by name: the member calls at the top of the node's function and of each function the route
	/// hands the places on through, and the payloads a body on the route binds before a call of the next function or of the
	/// node. The entering parent's own bindings are its scope's, which the closure reads by name.
	private static func bindingsMadeOnRoute(
		to node: DeclarationID,
		through route: [DeclarationID],
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> [String: SeamHoles.ValuesBinding] {
		var definitions = [String: SeamHoles.ValuesBinding]()
		// From the entered function down to the node, each with the parents above it on the route.
		for (index, function) in ([node] + route.dropLast()).enumerated().reversed() {
			let functionPath = pathFacts(of: function, through: Array(route.dropFirst(index)), in: world, heldInstanceProperties: heldInstanceProperties).path
			// A body on the route binds the payloads before its call of the next function; the entering parent's are its own.
			if index + 1 < route.count, let parentProperty = world.property(of: route[index]), let property = world.property(of: function) {
				for binding in seamHoles.valuesBindings(at: functionPath) + seamHoles.valuesBindings(onEdgeFrom: parentProperty, to: property) {
					definitions[binding.bindingName] = binding
				}
			}
			for binding in seamHoles.memberCallsInsideFunction(at: functionPath) {
				definitions[binding.bindingName] = binding
			}
		}
		return definitions
	}

	/// The type of the struct a route's binding `structName` declares, read along `path` from its end, or the name itself
	/// where no binding on the path declares it.
	private static func structType(named structName: String, along path: [Property], seamHoles: SeamHoles) -> TypeDescription {
		(0...path.count).reversed().lazy.compactMap { length in
			(seamHoles.memberCallsInsideFunction(at: Array(path.prefix(length))) + seamHoles.valuesBindings(at: Array(path.prefix(length)))).first { $0.bindingName == structName }?.boundType
		}.first ?? .simple(name: structName)
	}

	/// Whether `node`'s function, in a public mock's world whose `@Sendable` functions are handed the places its cycles
	/// enter, makes no member call on a route to a hole's place on a struct it does not bind itself
	/// (`SeamHoles.memberCallsInsideFunction(at:)`), as where the hole's family is not `@Sendable` and each parent makes
	/// the member call before `node`'s place, under the name of `node`'s level: the function reads no struct one parent's
	/// route binds and another's does not. Each parent's route is asked: the one function stands for the place of every
	/// route, and a route along which it would read a struct another parent's body binds makes it read one.
	static func readsNoStructOfARoute(
		_ node: DeclarationID,
		in world: some NodeRecordSources,
		slots: MockEnteredSlots?,
		seamHoles: SeamHoles?,
		heldInstanceProperties: HeldInstanceProperties,
	) -> Bool {
		guard let slots, slots.placesMustBeSendable, let seamHoles else { return false }
		return world.parents(of: node).allSatisfy { parent in
			let bindings = seamHoles.memberCallsInsideFunction(at: pathFacts(of: node, under: parent.parent, in: world, heldInstanceProperties: heldInstanceProperties).path)
			let namesBoundHere = Set(bindings.map(\.bindingName))
			return bindings.allSatisfy { namesBoundHere.contains($0.memberCall.parentName) }
		}
	}

	/// The name each parent binds the struct the member call binding `bindingName` is made on under, before the shared
	/// place of the node that makes it (`memberLevelPlacesOnEdge(to:from:in:seamHoles:heldInstanceProperties:)`).
	private static func levelName(readBy bindingName: String) -> String {
		"\(bindingName)_level"
	}

	/// Whether every struct `bindings`, member calls at the top of a node's function on the path `path` (`segments`), read
	/// that they do not bind themselves is a seam's builder or bound in the function of a node every path from the root to
	/// `node` passes through.
	private static func readsStructsBoundAboveEveryPlace(of node: DeclarationID, bindings: [SeamHoles.ValuesBinding], path: [(node: DeclarationID, segment: [Property])], in world: some NodeRecordSources, seamHoles: SeamHoles) -> Bool {
		let namesBoundHere = Set(bindings.map(\.bindingName))
		return bindings.map(\.memberCall.parentName).filter { !namesBoundHere.contains($0) }.allSatisfy { name in
			nodeBinding(name, along: path, seamHoles: seamHoles).map { isPassedThroughByEveryPath(to: node, node: $0, in: world) } ?? seamHoles.namesBoundForBuilders.contains(name)
		}
	}

	/// Each node above `declaration` on the path to it through `givenParents`, then through each node's first parent, with
	/// the segment of the path that ends at it (`sitePathSegment(to:building:from:in:isEdge:)`): `declaration`'s first, the
	/// root's child's last.
	private static func segments(above declaration: DeclarationID, through givenParents: [DeclarationID], in world: some NodeRecordSources) -> [(node: DeclarationID, segment: [Property])] {
		var segments = [(node: DeclarationID, segment: [Property])]()
		var node = declaration
		var remainingParents = givenParents[...]
		while node != world.rootDeclaration, let property = world.property(of: node), let parent = remainingParents.popFirst() ?? world.parents(of: node).first?.parent {
			segments.append((node, sitePathSegment(to: node, building: property, from: parent, in: world, isEdge: { _ in true })))
			node = parent
		}
		return segments
	}

	/// The node above the last of `path` (`segments(above:through:in:)`) whose function binds `name`, a struct a member call
	/// reads, or `nil` where none does.
	private static func nodeBinding(_ name: String, along path: [(node: DeclarationID, segment: [Property])], seamHoles: SeamHoles) -> DeclarationID? {
		// The site path grows by each property of each segment from the root down, and the first node whose segment reaches
		// a property where `name` is bound is the one.
		var sitePath = [Property]()
		return path.dropFirst().reversed().first { _, segment in
			segment.contains { property in
				sitePath.append(property)
				return seamHoles.memberCallsInsideFunction(at: sitePath).contains { $0.bindingName == name } || seamHoles.valuesBindings(at: sitePath).contains { $0.bindingName == name }
			}
		}?.node
	}

	/// Whether every path from the root of `world` to `declaration` passes through `node`.
	private static func isPassedThroughByEveryPath(to declaration: DeclarationID, node: DeclarationID, in world: some NodeRecordSources) -> Bool {
		guard node != world.rootDeclaration else { return true }
		var visited: Set = [world.rootDeclaration, node]
		var pending = [world.rootDeclaration]
		while let visitedNode = pending.popLast() {
			guard visitedNode != declaration else { return false }
			for target in world.edges(from: visitedNode) where visited.insert(target).inserted {
				pending.append(target)
			}
		}
		return true
	}

	/// The same at `path`, read with `lazilyInstantiatedInstanceProperties` as the instances the scopes above hold: the
	/// member calls of one of the node's paths.
	static func memberCallPlaces(seamHoles: SeamHoles, at path: [Property], readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>, leavingOut namesLeftUnread: Set<String> = []) -> [GeneratedCode] {
		guard seamHoles.makesMemberCallsInsideFunctions else { return [] }
		return seamHoles.memberCallsInsideFunction(at: path).filter { !namesLeftUnread.contains($0.bindingName) }.map { binding in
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
	/// other node binds nothing, so the first path the world reaches it by is read, and no other is walked. Where `parent`
	/// is given, the path reaches `declaration` from it: a member of a loop of builders binds its payloads before its loop
	/// in each parent's body (`seamLoopPayloads`).
	private static func pathFacts(
		of declaration: DeclarationID,
		under parent: DeclarationID? = nil,
		in world: some NodeRecordSources,
		heldInstanceProperties: HeldInstanceProperties,
	) -> (path: [Property], lazilyInstantiatedInstanceProperties: Set<Property>) {
		pathFacts(of: declaration, through: parent.map { [$0] } ?? [], in: world, heldInstanceProperties: heldInstanceProperties)
	}

	/// `pathFacts(of:under:in:heldInstanceProperties:)` along `givenParents`, `declaration`'s parent first, then through
	/// each node's first parent.
	private static func pathFacts(
		of declaration: DeclarationID,
		through givenParents: [DeclarationID],
		in world: some NodeRecordSources,
		heldInstanceProperties: HeldInstanceProperties,
	) -> (path: [Property], lazilyInstantiatedInstanceProperties: Set<Property>) {
		var path = [Property]()
		var scopesAbove = [DeclarationID]()
		var node = declaration
		var remainingParents = givenParents[...]
		while node != world.rootDeclaration, let property = world.property(of: node), let parent = remainingParents.popFirst() ?? world.parents(of: node).first?.parent {
			path.append(contentsOf: sitePathSegment(to: node, building: property, from: parent, in: world, isEdge: { _ in true }).reversed())
			node = parent
			scopesAbove.append(node)
		}
		var lazilyInstantiatedInstanceProperties = heldInstanceProperties.root
		for scopeNode in scopesAbove.reversed() {
			lazilyInstantiatedInstanceProperties = Self.lazilyInstantiatedInstanceProperties(
				handedBy: world.scope(of: scopeNode),
				takingCycleParameters: heldInstanceProperties.cycleParameters(of: scopeNode),
				holding: lazilyInstantiatedInstanceProperties,
			)
		}
		return (path.reversed(), lazilyInstantiatedInstanceProperties)
	}

	/// The properties the edge from `parent` to `declaration`, which builds `property`, adds to a site's path, as the tree's
	/// frames add theirs (`SeamBuilderParameters.BuildSite.sitePath`): the property, after, where the edge is a fill of a hole
	/// of the seam `parent` calls, what the path of a site inside that fill holds before the hole's property
	/// (`SeamSignature.Hole.pathBeforePropertyInItsFill`): the seam that holds the hole, where the called seam passes it up,
	/// and the properties from that seam's root to the hole's owner. A call's fills are its edges after its properties'.
	/// - Parameter isEdge: Whether the edge to `declaration` at the offset given is the one the path takes. A path that
	///   reaches the fill along its one parent takes its first edge to it; a walk of the paths to holes reached along several
	///   takes the edge of the body's entry it walks, or its case's first fill's, since two fills of one call can be one
	///   variant (`NodeRecords.pathEdgeOffsets(ofEntriesFollowing:from:in:)`).
	static func sitePathSegment(to declaration: DeclarationID, building property: Property, from parent: DeclarationID, in world: some NodeRecordVariantFacts, isEdge: (_ edgeOffset: Int) -> Bool) -> [Property] {
		let scope = world.scope(of: parent)
		let edges = world.edges(from: parent)
		let edgeIndex = edges.indices.first { edges[$0] == declaration && isEdge($0 - edges.startIndex) } ?? edges.startIndex
		let fillOrdinal = edgeIndex - edges.startIndex - scope.propertiesToGenerate.count
		var filledHoles = [SeamSignature.Hole]()
		for case let .fill(hole, _, _) in scope.holeArguments {
			filledHoles.append(hole)
		}
		guard filledHoles.indices.contains(fillOrdinal) else { return [property] }
		return filledHoles[fillOrdinal].pathBeforePropertyInItsFill + [property]
	}

	/// What `scope` hands its children as the instances of `LazilyInstantiated` properties, where the scopes above it hand
	/// it `instanceProperties` and its function takes `cycleParameters`, a lazy cycle closing on it: each parameter hides
	/// every declaration of its label above, a wrapper parameter offering its instance, as the tree's scope has it
	/// (`ScopeGeneratorUnderConstruction`'s `ownCycleParameters`); then the scope hides what its declarations shadow and
	/// adds what it declares lazily.
	static func lazilyInstantiatedInstanceProperties(handedBy scope: ConstructionScope, takingCycleParameters cycleParameters: [Property], holding instanceProperties: Set<Property>) -> Set<Property> {
		let cycleParameterLabels = Set(cycleParameters.map(\.label))
		return instanceProperties
			.filter { !cycleParameterLabels.contains($0.label) }
			.union(cycleParameters.compactMap(\.asLazilyInstantiatedInstancePropertyOfDeclaredBinding))
			.filter { !scope.declaredLabels.contains($0.label) }
			.union(scope.declaredLazilyInstantiatedInstanceProperties)
	}
}

/// What a seam's tree hands the scopes on a hole's route as the instances of `LazilyInstantiated` properties: the root's,
/// and the parameters of each function a lazy cycle closes on (`NodeRecords.lazilyInstantiatedInstanceProperties(handedBy:takingCycleParameters:holding:)`).
struct HeldInstanceProperties {
	/// The instances the seam's root reads through the wrappers it holds or is handed.
	let root: Set<Property>
	/// The parameters, in the generator's form, of each variant's function a lazy cycle closes on; empty where the world
	/// holds no cycle, or no hole whose route reads them.
	var cycleParametersByVariant = [[Property]]()
	/// Each declaration's first variant, the one a node off every route of several paths is placed as.
	let variantByDeclaration: [VariantID]

	/// The parameters of the function of `declaration`'s first variant a lazy cycle closes on.
	func cycleParameters(of declaration: DeclarationID) -> [Property] {
		cycleParametersByVariant.isEmpty ? [] : cycleParametersByVariant[Int(variantByDeclaration[Int(declaration)])]
	}

	/// The parameters of `variant`'s function a lazy cycle closes on.
	func cycleParameters(ofVariant variant: VariantID) -> [Property] {
		cycleParametersByVariant.isEmpty ? [] : cycleParametersByVariant[Int(variant)]
	}
}

extension NodeRecords {}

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
	/// `claimingName` names it.
	/// - Throws: `NodeRecordRefusal.builderLoopBoxed` where the tree binds them in a way these records do not: a boxed loop
	///   whose first member is a call that closes a cycle, or a member two bodies unbox from boxes of two names.
	static func seamLoopPayloads(
		in world: some NodeRecordSources & NodeRecordCycleFacts & NodeRecordEdgeFacts,
		bodies: [VariantID],
		entries: [[BodyEntry]],
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
		functionName: (VariantID) -> String,
		claimingName: (_ body: VariantID, _ name: String) -> String,
	) throws(NodeRecordRefusal) -> SeamLoopPayloads {
		var payloads = SeamLoopPayloads()
		// The box name and bindings each member is unboxed from.
		var unboxingKeyByMember = [VariantID: [String]]()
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
					let (path, instances) = pathFacts(of: world.declaration(of: member), under: world.declaration(of: parent), in: world, heldInstanceProperties: heldInstanceProperties)
					return (member: member, bindings: seamHoles.valuesBindings(at: path), instances: instances)
				}
				guard let first = members.first, bindings.contains(where: { !$0.bindings.isEmpty }) else { continue }
				// A member another parent builds outside a loop is a variant of its own there (`TypeFactsWorld.loopMembersSharedApart`
				// splits its `madeAgain`), so every variant a loop places is placed in a loop by every body, and leaves its payloads
				// to its loop.
				payloads.hoistedMembers.formUnion(members.compactMap(\.member))
				// The box's class holds the bindings in the order the parent declares its members, as the tree's does
				// (`ScopeGenerator.loopBoxes`); its arguments follow the order the body builds them in.
				let boxedBindings = world.edgeFacts(from: world.declaration(of: parent)).filter { $0.loop == loop && world.kind(of: $0.child) != .alias }.flatMap { edge in
					seamHoles.valuesBindings(at: pathFacts(of: edge.child, under: world.declaration(of: parent), in: world, heldInstanceProperties: heldInstanceProperties).path).filter { $0.formsRunAfter == nil }
				}
				let isBoxed = seamHoles.holdsLoopPayloadsInBoxes && boxedBindings.count > 1 && !members.contains { buildsInSendableFunction($0.declaration, in: world) }
				guard isBoxed else {
					payloads.placesBeforeEntry[parent, default: [:]][first.entryIndex] = bindings.flatMap { HoleSitePlaces.valuesBindingPlaces(of: $0.bindings, readingInstancesOf: $0.instances) ?? [] }
					continue
				}
				guard let firstMember = first.member else { throw .builderLoopBoxed }
				let name = claimingName(parent, ReservedName.loopLevelsName(of: functionName(firstMember)))
				let type = LoopLevelsType(holding: boxedBindings)
				if payloads.loopLevelsTypes[type.name] == nil {
					payloads.loopLevelsTypes[type.name] = type.declaration
				}
				var places = [GeneratedCode]()
				var arguments = [String]()
				var reads = [PlaceRead]()
				for (member, memberBindings, instances) in bindings {
					places += HoleSitePlaces.valuesBindingPlaces(of: memberBindings.filter { $0.formsRunAfter != nil }, readingInstancesOf: instances) ?? []
					let boxed = memberBindings.filter { $0.formsRunAfter == nil }
					for binding in boxed {
						arguments.append("\(binding.bindingName): \(binding.expression(readingInstancesOf: instances))")
						reads += binding.reads(readingInstancesOf: instances)
					}
					payloads.boxedMembers.insert(member)
					guard !boxed.isEmpty else { continue }
					// A member whose place the bodies of two builds of its parent share reads a box each build binds of its own, under
					// one name and the same bindings, so one place serves both.
					let unboxingKey = [name] + boxed.flatMap { [$0.bindingName, $0.boundType.asSource] }
					guard unboxingKeyByMember[member, default: unboxingKey] == unboxingKey else { throw .builderLoopBoxed }
					unboxingKeyByMember[member] = unboxingKey
					payloads.unboxingPlacesByMember[member] = boxed.map { LoopLevelsType.unboxingPlace(of: $0.bindingName, boundType: $0.boundType, from: name) }
				}
				places.append(LoopLevelsType.place(named: name, ofType: type.name, arguments: arguments, reads: reads))
				payloads.placesBeforeEntry[parent, default: [:]][first.entryIndex] = places
			}
		}
		return payloads
	}
}

extension NodeRecords {
	/// A payload a function of a seam's builder loop makes through a closure it takes, where the payload is made from one
	/// that only some calls of the function bind: the function of `C` in a loop of `T` and `C` with a hole beneath `T`,
	/// which the root calls having bound `C`'s payload, and `T` calls having bound none, makes `T`'s payload for its call of
	/// `T` from `C`'s where the root calls it, and hands on `T`'s own where `T` calls it, as today's tree, whose `C` beneath
	/// `T` closes on the `T` above it. Both are values of the one scope type of `T`'s level, so the function takes one
	/// closure from what it holds to that type, and each call makes the closure from what it holds: from the payload its
	/// edge binds, or from the payload it holds itself. A call that holds neither takes the closure from its own callers
	/// (`edgeBindingParametersByVariant`'s fold). A function that holds `T`'s payload, which a call from a function that
	/// takes the closure binds, takes the closure too and hands it on, so that each lap makes `T`'s payload from its own
	/// values where the one function is also called apart from the loop, whose call makes the closure from the payload it
	/// binds for `T`, unless that call's body also makes the closure from `C`'s payload, which would declare it twice.
	struct SeamPayloadMaker {
		/// The binding of the payload the function makes, as its tree binds it on the edge to the call.
		let binding: SeamHoles.ValuesBinding
		/// The closure the function takes.
		let parameter: TypeFactsParameter

		/// The maker of `binding`'s payload; `nil` where the binding reads a struct the function binds besides the payload
		/// it is made from, which the closure does not take.
		init?(binding: SeamHoles.ValuesBinding) {
			guard binding.formsRunAfter == nil, !binding.isLetChild, binding.carrierUse?.structBindingName == nil else { return nil }
			self.binding = binding
			parameter = TypeFactsParameter(
				property: Property(
					label: ReservedName.seamPayloadMakerName(of: binding.bindingName),
					typeDescription: .closure(arguments: binding.fields.map(\.property.typeDescription), isAsync: false, doesThrow: false, returnType: binding.boundType),
				),
				readsInstanceOfWrapper: false,
			)
		}

		/// The name of the closure.
		var name: String {
			parameter.property.label
		}

		/// The name of the payload the payload is made from, which only some calls bind.
		var madeFromName: String {
			binding.memberCall.parentName
		}

		/// The place in the function's body that binds the payload: the closure called with the values the body holds.
		func bindingPlace(readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>) -> GeneratedCode {
			let line = "let \(binding.bindingName) = \(name)(\(SeamHoles.valuesArguments(of: binding.fields, readingInstancesOf: lazilyInstantiatedInstanceProperties, labeled: false)))"
			let reads = [PlaceRead(argumentLabel: name, label: name, property: parameter.property, source: .binding(label: name))]
				+ binding.reads(readingInstancesOf: lazilyInstantiatedInstanceProperties).filter { $0.label != madeFromName }
			return .place(PlacePlan(code: .text("\(line)\n"), record: .alias(AliasPlaceRecord(property: Property(label: binding.bindingName, typeDescription: binding.boundType), fulfillingProperty: nil, text: line, reads: reads))))
		}

		/// The place in a calling body that binds the closure before the call: making the payload from the payload the call
		/// binds where `makesFromBinding`, and otherwise handing on the payload the body holds.
		func closurePlace(makesFromBinding: Bool) -> GeneratedCode {
			let read = makesFromBinding ? madeFromName : binding.bindingName
			let parameters = binding.fields.map { makesFromBinding ? $0.property.asSource : "_: \($0.property.typeDescription.asSource)" }
			let made = makesFromBinding ? binding.expression(readingInstancesOf: []) : binding.bindingName
			let line = "let \(name): \(parameter.property.typeDescription.asSource) = { (\(parameters.joined(separator: ", "))) in \(made) }"
			let reads = [PlaceRead(argumentLabel: read, label: read, property: Property(label: read, typeDescription: .simple(name: read)), source: .binding(label: read))]
			return .place(PlacePlan(code: .text("\(line)\n"), record: .alias(AliasPlaceRecord(property: parameter.property, fulfillingProperty: nil, text: line, reads: reads))))
		}
	}
}
