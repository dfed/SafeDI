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

/// The scope values a call that fills builders hands down its levels (step 3, row 1): the struct of each level of the
/// calling seam's own enums that a fill inside the call reads (`SeamHoles.innerScopes(at:innerKey:)`), made from the
/// calling seam's signature and the call's node, with no `Scope` and no name the call allocates. Empty for a call a root
/// that is no seam makes, whose tree holds no hole.
struct FillInnerScopes: Sendable {
	/// What each fill of the call takes after its case's values: one parameter per struct of the calling seam's levels that
	/// the inner seam hands the fill, in the order of their names. One entry per case the call fills, in the order of the
	/// call's hole arguments, keyed by the case (`ScopeGenerator.fillCaseKey(of:)`).
	let fills: [Fill]
	/// For each enum of the called seam, in the order the called seam declares them, the name of the scope value its
	/// dispatcher is handed, and the structs a level function of it takes where the call's case returns the called
	/// seam's struct (`FillDispatcher.innerScopeName`, `FillDispatcher.carriedInnerScopes`); an enum with neither is left out.
	let enums: [Enum]
	/// The path of the call from the root of the calling seam's tree, and that seam's holes, which the dispatchers read
	/// the structs a call hands its root dispatcher from (`FillDispatchers`); `nil` for a call a root that is no seam makes.
	fileprivate let callingSeam: (callPath: [Property], seamHoles: SeamHoles)?

	/// The path of the call from the root of the tree whose holes its fills read the levels of, and those holes
	/// (`callingSeam`), which the facts of the call's fills read (`FillFacts.of(call:in:levelsOfCallingTree:)`).
	var levelsOfCallingTree: (callPath: [Property], seamHoles: SeamHoles)? {
		callingSeam
	}

	struct Fill: Equatable, Sendable {
		let caseKey: String
		/// The key of the fill of the case's first place (`ScopeGenerator.fillKey(of:)`), which the dispatchers' cases name.
		let fillKey: String
		let innerScopeParameters: [Field]
	}

	struct Enum: Equatable, Sendable {
		let key: SeamSignature.ScopeEnum.Key
		let innerScopeName: String?
		/// `nil` where the call's case returns no struct of the called seam.
		let carriedInnerScopes: [Field]?
	}

	/// A parameter, compared by its label and type.
	struct Field: Equatable, Sendable {
		let label: String
		let type: TypeDescription
	}

	/// The inner scope levels of `call`, a call of another module's public mock in a mock root's world. The struct of each
	/// level of the mock root's own enums a fill inside the call reads is handed down as a seam's tree hands it
	/// (`of(call:in:seamTree:)`), where the mock root is a public mock whose tree holds places (`mockRootHoles`); any other
	/// mock root has no levels, so the call's fills take none, as for a root's seam call.
	/// - Parameter mockRootHoles: The holes of the mock root, a public mock, by path, made from the builders its tree is
	///   built with (`ScopeGenerator.mockBuilders`); `nil` where it has none.
	/// A call inside a fill of an enclosing call that reaches one of its levels is answered before
	/// (`PublicMockEnclosingCalls.of(call:in:mockRootHoles:)`).
	static func ofPublicMockCall(_ call: DeclarationID, in world: some NodeRecordSources & NodeRecordFillFacts, mockRootHoles: SeamHoles?) throws(NodeRecordRefusal) -> FillInnerScopes {
		guard let mockRootHoles else {
			return levelsTakingNoStruct(of: world.scope(of: call))
		}
		return Self.levels(of: world.scope(of: call), callPath: Self.shortestPath(to: call, in: world), seamHoles: mockRootHoles)
	}

	/// The inner scope levels of `call`, a node of `world` whose construction fills a builder of the seam it calls.
	/// - Parameters:
	///   - seamTree: What `world`'s root, where it is a seam, is handed: its signature, whose holes the fills' places are;
	///     `nil` for a root that is no seam.
	///   - enclosing: What the calls whose fills hold the call declare: a fill of a place one of them fills is theirs, which
	///     the call passes by name, so the call makes no levels of it.
	/// - Throws: `NodeRecordRefusal.fill` where the call re-enters the levels of an enclosing call no fill on its first route
	///   holds it beneath, or is of a public mock.
	static func of(call: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, enclosing: EnclosingFilledCalls) throws(NodeRecordRefusal) -> FillInnerScopes {
		let scope = world.scope(of: call)
		// A call inside a fill that re-enters an enclosing call's levels is handed that call's fills and dispatchers, which
		// `enclosing` holds. A call on a cycle is laid out where each route builds it, where a fill closing its cycle calls it
		// by name: with no enclosing call's fills it declares its own; handed them, it is laid out where every route reaches it
		// through a fill, or where it re-enters itself alone, whose route through no fill is laid out outside every fill and
		// declares its own fills there; another call a route reaches through no fill would be built outside the fill that
		// declares the functions it names. A call of a public mock, whose caller declares level functions, is
		// `ofPublicMockCall(_:in:mockRootHoles:)`'s.
		guard scope.publicMockCall == nil, !Self.reentersEnclosingCall(call, in: world) || (enclosing.names.isEmpty ? world.isOnCycle(call) : !world.isOnCycle(call) || !Self.isReachedThroughNoFill(call, in: world) || Self.reentersOnlyItself(call, in: world)) else { throw .fill }
		guard let seamTree, !seamTree.signature.holes.isEmpty else {
			return Self.levelsTakingNoStruct(of: scope, enclosing: enclosing)
		}
		// A call inside a fill of a seam's own tree reads its levels at its site path through the fill
		// (`SeamSignature.Hole.pathBeforePropertyInItsFill`), where a call that re-enters an enclosing call's level function
		// takes the struct its own case's member returns (`SeamHoles.carriedStruct(at:innerKey:carrying:)`).
		return Self.levels(of: scope, callPath: Self.shortestPath(to: call, in: world), seamHoles: SeamHoles(of: seamTree.seamRoot, seamType: seamTree.seamType))
	}

	/// The levels of the call `scope`, made where the tree of its world's root holds no hole: each fill takes no struct of
	/// a level, and no enum of the called seam is handed one.
	private static func levelsTakingNoStruct(of scope: ConstructionScope, enclosing: EnclosingFilledCalls = EnclosingFilledCalls()) -> FillInnerScopes {
		var fills = [Fill]()
		var seenCaseKeys = Set<String>()
		for case let .fill(hole, _, _) in scope.holeArguments where !enclosing.declares(ScopeGenerator.fillKey(of: hole)) && seenCaseKeys.insert(ScopeGenerator.fillCaseKey(of: hole)).inserted {
			fills.append(Fill(caseKey: ScopeGenerator.fillCaseKey(of: hole), fillKey: ScopeGenerator.fillKey(of: hole), innerScopeParameters: []))
		}
		return FillInnerScopes(fills: fills, enums: [], callingSeam: nil)
	}

	/// The levels of the call `scope`, at `callPath` from the root of a tree whose holes are `seamHoles`: a seam's own tree,
	/// or a public mock's tree built with its builders.
	private static func levels(of scope: ConstructionScope, callPath: [Property], seamHoles: SeamHoles) -> FillInnerScopes {
		var fills = [Fill]()
		var seenCaseKeys = Set<String>()
		let calledBuilders = scope.calledBuilders
		for case let .fill(hole, _, _) in scope.holeArguments where seenCaseKeys.insert(ScopeGenerator.fillCaseKey(of: hole)).inserted {
			let calledRootKey = calledBuilders?.keyOfFirstBuilderReaching(hole)
			let innerKey = calledRootKey.flatMap { seamHoles.carriesStruct(at: callPath, innerKey: $0) ? $0 : nil } ?? SeamSignature.ScopeEnum.rootKey(of: hole)
			fills.append(Fill(
				caseKey: ScopeGenerator.fillCaseKey(of: hole),
				fillKey: ScopeGenerator.fillKey(of: hole),
				innerScopeParameters: seamHoles.innerScopes(at: callPath, innerKey: innerKey).map { Field(label: $0.name, type: $0.enumType) },
			))
		}
		var enums = [Enum]()
		var seenEnumKeys = Set<SeamSignature.ScopeEnum.Key>()
		for scopeEnum in calledBuilders?.scopeEnums ?? [] where seenEnumKeys.insert(scopeEnum.key).inserted {
			let innerScopeName = seamHoles.innerScope(at: callPath, innerKey: scopeEnum.key)?.name
			let carriedInnerScopes = seamHoles.carriesStruct(at: callPath, innerKey: scopeEnum.key)
				? seamHoles.innerScopes(at: callPath, innerKey: scopeEnum.key).map { Field(label: $0.name, type: $0.enumType) }
				: nil
			guard innerScopeName != nil || carriedInnerScopes != nil else { continue }
			enums.append(Enum(key: scopeEnum.key, innerScopeName: innerScopeName, carriedInnerScopes: carriedInnerScopes))
		}
		return FillInnerScopes(fills: fills, enums: enums, callingSeam: (callPath, seamHoles))
	}

	/// Whether `call` is inside a fill of an enclosing call that reaches a level of a seam `call` reaches too
	/// (`reentersEnclosingCall(_:ancestors:in:)`), read along every path from the root.
	static func reentersEnclosingCall(_ call: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> Bool {
		reentersEnclosingCall(call, ancestors: ancestors(of: call, in: world), in: world)
	}

	/// Whether some node above `declaration` along some path from the root is a fill. Read from the world's parents
	/// (`TypeFactsWorld.parents(of:)`): a map of every node's callers made for each call grew with the calls times the world.
	static func isInsideFill(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> Bool {
		var visited = Set<DeclarationID>()
		var stack = world.parents(of: declaration).map(\.parent)
		while let ancestor = stack.popLast() {
			guard visited.insert(ancestor).inserted else { continue }
			if world.construction(of: ancestor) == .fill {
				return true
			}
			stack.append(contentsOf: world.parents(of: ancestor).map(\.parent))
		}
		return false
	}

	/// Whether some path from the root reaches `declaration` through no fill. Read from the world's parents, each node once.
	static func isReachedThroughNoFill(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> Bool {
		var visited = Set<DeclarationID>()
		var stack = [declaration]
		while let node = stack.popLast() {
			guard visited.insert(node).inserted else { continue }
			if node == world.rootDeclaration {
				return true
			}
			for parent in world.parents(of: node).map(\.parent) where world.construction(of: parent) != .fill {
				stack.append(parent)
			}
		}
		return false
	}

	/// Whether the only call above `call`, along every path from the root, is `call` itself, which its cycle re-enters.
	static func reentersOnlyItself(_ call: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> Bool {
		ancestors(of: call, in: world).allSatisfy { $0 == call || world.scope(of: $0).calledBuilders == nil }
	}

	/// The nodes above `declaration` along every path from the root, read from the world's parents
	/// (`TypeFactsWorld.parents(of:)`): a map of every node's callers made for each call grew with the calls times the world.
	private static func ancestors(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> [DeclarationID] {
		var visited = Set<DeclarationID>()
		var ancestors = [DeclarationID]()
		var stack = world.parents(of: declaration).map(\.parent)
		while let ancestor = stack.popLast() {
			guard visited.insert(ancestor).inserted else { continue }
			ancestors.append(ancestor)
			stack.append(contentsOf: world.parents(of: ancestor).map(\.parent))
		}
		return ancestors
	}

	/// Whether a call among `ancestors`, the nodes above `call`, reaches a level of a seam `call` reaches too. A seam call's
	/// edges are its fills, so every call above `call` encloses it in a fill.
	static func reentersEnclosingCall(_ call: DeclarationID, ancestors: some Sequence<DeclarationID>, in world: some NodeRecordVariantFacts) -> Bool {
		guard let calledBuilders = world.scope(of: call).calledBuilders else { return false }
		// A level is reached in either form: a `@Sendable` builder of the call can reuse an enclosing call's plain level.
		let levels = Set(calledBuilders.scopeEnums.map { ReachedLevel(seamType: $0.key.seamType, holeType: $0.key.holeType, describedType: $0.key.describedType) })
		return ancestors.contains { ancestor in
			world.scope(of: ancestor).calledBuilders?.scopeEnums.contains { levels.contains(ReachedLevel(seamType: $0.key.seamType, holeType: $0.key.holeType, describedType: $0.key.describedType)) } ?? false
		}
	}

	/// A level of a seam, in either form (`SeamSignature.ScopeEnum.Key` without `isSendable`).
	private struct ReachedLevel: Hashable {
		let seamType: TypeDescription
		let holeType: SeamSignature.HoleType
		let describedType: TypeDescription?
	}

	/// The properties on a shortest path from `world`'s root to `declaration`, the first in the order of the world's parents.
	/// Every path to a call reads its levels alike, so one path serves them all: the scope values a call hands its fills are
	/// named by the call's node of the seam's graph, never by the path to it (`SeamBuilderFamilies.innerScopeNames`), and the
	/// structs the tree binds before the call are named once for every path that binds them (`memberBindingNames`), so a
	/// call reached on several paths takes one record. Read from the world's parents, from `declaration` up, each node once.
	private static func shortestPath(to declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> [Property] {
		var childOnPathByNode = [DeclarationID: DeclarationID]()
		var visited: Set<DeclarationID> = [declaration]
		var queue = [declaration]
		var next = 0
		while next < queue.count, !visited.contains(world.rootDeclaration) {
			let node = queue[next]
			next += 1
			for parent in world.parents(of: node) where visited.insert(parent.parent).inserted {
				childOnPathByNode[parent.parent] = node
				queue.append(parent.parent)
			}
		}
		var path = [Property]()
		var current = world.rootDeclaration
		while let child = childOnPathByNode[current] {
			// A node a fill builds adds what a site inside the fill holds before the hole's property, as the tree's paths do
			// (`SeamSignature.Hole.pathBeforePropertyInItsFill`), so a call inside a fill finds the structs its case returns.
			if let property = world.property(of: child) {
				path += NodeRecords.sitePathSegment(to: child, building: property, from: current, in: world, isEdge: { _ in true })
			}
			current = child
		}
		return path
	}
}

/// The dispatchers a call that fills builders declares (step 3, row 3): one per level of the called seam's enums that leads
/// to a place the call fills, each with the parameters it takes, found as a fixed point over what the fills take
/// (`ScopeGenerator.FillDispatcher.dispatchers` and `dispatcherParameters(of:fillReads:)`), and what the call passes each
/// builder it fills. Keyed by dispatcher key and fill key, never by name: each dispatcher and fill is named by a placeholder
/// until names are asked for by key.
struct FillDispatchers: Sendable {
	/// Every dispatcher the call declares, in the order its builders first reach them. Whether a dispatcher is `@Sendable` is
	/// decided later (row 4), so each record says it is not.
	let dispatchers: [DispatcherRecord]
	/// What the call passes each builder it fills, in the order of the called seam's builders.
	let builtClosures: [Closure]
	/// The case key of each fill the call passes (`ScopeGenerator.fillCaseKey(of:)`), by its fill key, which names a fill
	/// target when the dispatchers are named (`named(by:)`).
	var fillCaseKeyByFillKey = [String: String]()

	/// These dispatchers named by `names`, as `of(call:in:fillParameters:innerScopes:names:)` names them, so that a call
	/// finds its dispatchers once: every name they hold is a dispatcher's function, claimed in the order the dispatchers are
	/// declared as `names` claims them, or a fill's. `nil` where a dispatcher takes a struct of the calling tree's levels,
	/// whose name the call's allocator claims after the dispatchers' (`CarriedInnerScope.upName`), so those are found again.
	func named(by names: FillNames, enclosing: EnclosingFilledCalls) -> FillDispatchers? {
		guard dispatchers.allSatisfy(\.dispatcher.carriedInnerScopes.isEmpty) else { return nil }
		let dispatcherKeys = Set(dispatchers.map(\.key))
		/// The name of a case's target of `key`, as the call names it: a dispatcher's function, or the function an enclosing
		/// call declares of the key (`EnclosingFilledCalls`), or else the function of a fill the call passes. A place's case
		/// targets the fill of a filled site among the call's hole arguments, and every other case a dispatcher.
		func name(ofTarget key: String) -> String {
			if dispatcherKeys.contains(key) {
				names.functionName(ofDispatcher: key) ?? ""
			} else if let name = enclosing.functionNameByKey[key] {
				name
			} else {
				fillCaseKeyByFillKey[key].flatMap(names.functionName(ofFill:)) ?? "fill \(key)"
			}
		}
		let namedDispatchers = dispatchers.map { record in
			var dispatcher = record.dispatcher
			dispatcher.functionName = names.functionName(ofDispatcher: dispatcher.key) ?? ""
			dispatcher.cases = dispatcher.cases.map { dispatcherCase in
				var dispatcherCase = dispatcherCase
				if let key = dispatcherCase.target?.key {
					dispatcherCase.target?.name = name(ofTarget: key)
				}
				return dispatcherCase
			}
			return DispatcherRecord(dispatcher: dispatcher, parameters: record.parameters, isSendable: record.isSendable)
		}
		var named = FillDispatchers(dispatchers: namedDispatchers, builtClosures: builtClosures)
		named.fillCaseKeyByFillKey = fillCaseKeyByFillKey
		return named
	}

	/// What a call passes a builder it fills: the call of its root dispatcher, handed the structs of the calling seam's levels
	/// the fills take (`BuiltClosure`).
	struct Closure: Equatable, Sendable {
		/// The builder's argument label, as the call passes it.
		let label: String
		let rootDispatcherKey: String
		/// The dispatchers the root dispatcher's cases reach, itself first, in the order the call declares them.
		let dispatcherKeys: [String]
		/// The fills those dispatchers' cases reach, in the order the call declares the dispatchers and their cases.
		let fillKeys: [String]
		let carriedStructs: [BuiltClosure.CarriedStructRead]
		/// The struct the call hands the root dispatcher for each struct of the calling tree's levels it takes, by the name
		/// the fills take it under, which a public mock's caller passes its root level function
		/// (`PublicMockLevelFunctions.Root.carriedStructs`).
		let carriedStructNames: [String: String]
		/// The same structs' bindings, in the order of `carriedStructs`, which a seam call hands its root dispatcher
		/// (`FilledCallRecords.carriedStructNames`).
		let carriedStructBindings: [String]
	}

	/// The dispatchers of `call`, a node of `world` whose construction fills a builder of the seam it calls.
	/// - Parameters:
	///   - fillParameters: What each fill of the call takes after its case's values, by the fill's key
	///     (`ScopeGenerator.fillKey(of:)`), in the order of the call's hole arguments.
	///   - innerScopes: `FillInnerScopes.of(call:in:seamTree:)` of the call.
	///   - names: The call's names (`FillNames`), which its dispatchers and their cases' targets are named by; placeholders
	///     where `nil`, which no record's identity reads.
	///   - enclosing: What the calls whose fills hold the call declare (`EnclosingFilledCalls`): a level an enclosing call
	///     declares a dispatcher of is that call's, which this call's cases call by name.
	///   - madeDispatchers: `unnamed(of:in:innerScopes:enclosing:)` of the call, where its caller made them already; read
	///     only where `names` is `nil`.
	static func of(call: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts, fillParameters: [(fillKey: String, parameters: [SeamSignature.Hole.Field])], innerScopes: FillInnerScopes, enclosing: EnclosingFilledCalls, names callNames: FillNames? = nil, madeDispatchers: [ScopeGenerator.FillDispatcher]? = nil) -> FillDispatchers {
		let scope = world.scope(of: call)
		guard let calledBuilders = scope.calledBuilders else { return FillDispatchers(dispatchers: [], builtClosures: []) }
		let (filledSites, fillCaseKeyByFillKey) = filledSitesAndCaseKeys(of: scope)
		let dispatchers = callNames == nil ? madeDispatchers ?? dispatchers(of: scope, calledBuilders: calledBuilders, filledSites: filledSites, innerScopes: innerScopes, enclosing: enclosing, names: nil) : dispatchers(of: scope, calledBuilders: calledBuilders, filledSites: filledSites, innerScopes: innerScopes, enclosing: enclosing, names: callNames)
		var fillReads = [String: [SeamSignature.Hole.Field]]()
		for (fillKey, parameters) in fillParameters {
			fillReads[fillKey] = parameters
		}
		fillReads.merge(ScopeGenerator.FillDispatcher.reusedTargetReads(of: dispatchers), uniquingKeysWith: { fill, _ in fill })
		let parametersByKey = ScopeGenerator.FillDispatcher.dispatcherParameters(of: dispatchers, fillReads: fillReads)
		let dispatcherByKey = Dictionary(dispatchers.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		var builtClosures = [Closure]()
		let filledSiteNumbers = calledBuilders.siteNumbers(of: filledSites)
		for builder in calledBuilders.builders where calledBuilders.reaches(anyOf: filledSiteNumbers, from: builder.enumKey, onRoutesOf: nil) {
			// As the call's builder argument decides it: a builder that takes the called seam's struct is handed its root
			// level's struct, unless a level of the called seam's hole type keeps its enum form to pass a scope value on.
			// A call of another module's public mock keeps its dispatchers in enum form, from which its level functions are made.
			let returnsBuilderStruct = scope.publicMockCall == nil && builder.takesBuilderStruct && !calledBuilders.builders.contains { calledBuilder in
				calledBuilder.enumKey.holeType == builder.enumKey.holeType
					&& (innerScopes.enums.contains { $0.key == calledBuilder.enumKey && $0.innerScopeName != nil && $0.carriedInnerScopes == nil }
						|| enclosing.functionNameByKey[ScopeGenerator.FillDispatcher.key(of: calledBuilder.enumKey)] != nil)
			}
			let rootDispatcherKey = ScopeGenerator.FillDispatcher.key(of: builder.enumKey, returnsBuilderStruct: returnsBuilderStruct)
			var dispatcherKeys = [String]()
			var fillKeys = [String]()
			var keysToVisit = [rootDispatcherKey]
			var visited = Set<String>()
			while let key = keysToVisit.popLast() {
				guard visited.insert(key).inserted, let dispatcher = dispatcherByKey[key] else { continue }
				keysToVisit.append(contentsOf: dispatcher.cases.reversed().compactMap(\.target?.key).filter { dispatcherByKey[$0] != nil })
			}
			for dispatcher in dispatchers where visited.contains(dispatcher.key) {
				dispatcherKeys.append(dispatcher.key)
				for target in dispatcher.cases.compactMap(\.target) where dispatcherByKey[target.key] == nil && !fillKeys.contains(target.key) {
					fillKeys.append(target.key)
				}
			}
			var carriedStructs = [BuiltClosure.CarriedStructRead]()
			var carriedStructNames = [String: String]()
			var carriedStructBindings = [String]()
			// A call that re-enters an enclosing call's root level function hands it, for each struct it takes, what the member
			// of the call's own case of that struct's level returns (`SeamHoles.carriedStruct(at:innerKey:carrying:)`).
			if dispatcherByKey[rootDispatcherKey] == nil, let reusedInnerScopes = enclosing.carriedInnerScopesByKey[rootDispatcherKey] {
				for carriedInnerScope in reusedInnerScopes {
					guard let callingSeam = innerScopes.callingSeam,
					      let carriedStruct = callingSeam.seamHoles.carriedStruct(at: callingSeam.callPath, innerKey: builder.enumKey, carrying: carriedInnerScope.type)
					else { continue }
					carriedStructs.append(BuiltClosure.CarriedStructRead(upName: carriedInnerScope.upName, structType: carriedInnerScope.type))
					carriedStructNames[carriedInnerScope.name] = carriedStruct
					carriedStructBindings.append(carriedStruct)
				}
			}
			for carriedInnerScope in dispatcherByKey[rootDispatcherKey]?.carriedInnerScopes ?? [] {
				guard let callingSeam = innerScopes.callingSeam,
				      let carriedStruct = callingSeam.seamHoles.carriedStruct(at: callingSeam.callPath, innerKey: builder.enumKey, innerScopeName: carriedInnerScope.name)
				else { continue }
				carriedStructs.append(BuiltClosure.CarriedStructRead(upName: carriedInnerScope.upName, structType: carriedInnerScope.type))
				carriedStructNames[carriedInnerScope.name] = carriedStruct
				carriedStructBindings.append(carriedStruct)
			}
			builtClosures.append(Closure(label: builder.generatedOnlyArgumentLabel, rootDispatcherKey: rootDispatcherKey, dispatcherKeys: dispatcherKeys, fillKeys: fillKeys, carriedStructs: carriedStructs, carriedStructNames: carriedStructNames, carriedStructBindings: carriedStructBindings))
		}
		var found = FillDispatchers(
			dispatchers: dispatchers.map { DispatcherRecord(dispatcher: $0, parameters: parametersByKey[$0.key, default: []], isSendable: false) },
			builtClosures: builtClosures,
		)
		found.fillCaseKeyByFillKey = fillCaseKeyByFillKey
		return found
	}

	/// The dispatchers of `call` named with placeholders (`of(call:in:fillParameters:innerScopes:enclosing:names:madeDispatchers:)`),
	/// which no record's identity reads: what the call's fill facts (`FillFacts.of(call:in:levelsOfCallingTree:enclosing:madeDispatchers:)`)
	/// and its records both read, made once for both, since finding a call's dispatchers is most of making its records.
	/// `nil` for a call that calls no seam's builders.
	static func unnamed(of call: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts, innerScopes: FillInnerScopes, enclosing: EnclosingFilledCalls) -> [ScopeGenerator.FillDispatcher]? {
		let scope = world.scope(of: call)
		return scope.calledBuilders.map { dispatchers(of: scope, calledBuilders: $0, filledSites: filledSitesAndCaseKeys(of: scope).filledSites, innerScopes: innerScopes, enclosing: enclosing, names: nil) }
	}

	/// The sites of `scope`'s fills, and each fill's case key by its key.
	private static func filledSitesAndCaseKeys(of scope: ConstructionScope) -> (filledSites: Set<SeamSignature.Hole.Site>, fillCaseKeyByFillKey: [String: String]) {
		var filledSites = Set<SeamSignature.Hole.Site>()
		var fillCaseKeyByFillKey = [String: String]()
		for case let .fill(hole, _, _) in scope.holeArguments {
			filledSites.insert(hole.site)
			fillCaseKeyByFillKey[ScopeGenerator.fillKey(of: hole)] = ScopeGenerator.fillCaseKey(of: hole)
		}
		return (filledSites, fillCaseKeyByFillKey)
	}

	/// The dispatchers of the call `scope` makes, named by `callNames`, or with placeholders where `nil`, beneath the calls
	/// `enclosing` names.
	private static func dispatchers(of scope: ConstructionScope, calledBuilders: CalledBuilders, filledSites: Set<SeamSignature.Hole.Site>, innerScopes: FillInnerScopes, enclosing: EnclosingFilledCalls, names callNames: FillNames?) -> [ScopeGenerator.FillDispatcher] {
		GenerationWork.record(1, by: .findingDispatchersOfAFilledCall)
		var fillNames = [String: String]()
		for case let .fill(hole, _, _) in scope.holeArguments {
			let fillKey = ScopeGenerator.fillKey(of: hole)
			fillNames[fillKey] = enclosing.functionNameByKey[fillKey] ?? callNames?.functionName(ofFill: ScopeGenerator.fillCaseKey(of: hole)) ?? "fill \(fillKey)"
		}
		var innerScopeNameByKey = [SeamSignature.ScopeEnum.Key: String]()
		var carriedInnerScopesByKey = [SeamSignature.ScopeEnum.Key: [(name: String, type: TypeDescription)]]()
		for scopeEnum in innerScopes.enums {
			innerScopeNameByKey[scopeEnum.key] = scopeEnum.innerScopeName
			carriedInnerScopesByKey[scopeEnum.key] = scopeEnum.carriedInnerScopes?.map { (name: $0.label, type: $0.type) }
		}
		// The call's names claim its fills' functions before its dispatchers', each dispatcher's in the order the call declares
		// them, which `FillDispatcher.dispatchers` claims them in: an allocator holding the fills' names claims the same.
		// Placeholder names otherwise: no name reaches a record's identity.
		var names = GeneratedNameAllocator(reserving: callNames.map { Set($0.reservedNames).union($0.fills.map(\.functionName)) } ?? [])
		// A level an enclosing call declares a dispatcher of is that call's, which this call's cases call by name, handing it
		// the structs it carries (`EnclosingFilledCalls`).
		return ScopeGenerator.FillDispatcher.dispatchers(
			of: calledBuilders,
			filledSites: filledSites,
			enclosingDispatchers: enclosing.functionNameByKey,
			fillNames: fillNames,
			names: &names,
			innerScopeNameByKey: innerScopeNameByKey,
			carriedInnerScopesByKey: carriedInnerScopesByKey,
			enclosingCarriedInnerScopes: enclosing.carriedInnerScopesByKey,
			// A call of another module's public mock decides per route, as `Scope` makes its dispatchers.
			decidesPerRoute: scope.publicMockCall != nil,
		)
	}
}

/// A call's inner scope levels and dispatchers as the tree makes them, handed to a test beside node records'
/// (`FillInnerScopes`, `FillDispatchers`): the call's property, its fills that emit code, in its children's order, what
/// each fill takes beyond its case's payload, by key, its dispatchers through `projection(of:parameters:)`, and what it
/// passes each builder it fills. Names a call allocates are left out.
struct FillLevelsObservation: Sendable {
	let call: Property
	/// The tree's fills of the call, each with the levels it takes.
	let fills: [FillInnerScopes.Fill]
	/// The keys of the fills whose trees read the levels they are offered (`ScopeGenerator.readsFillInnerScopes`): a fact of
	/// the fill's subtree, which row 1 does not decide; every other fill takes none of the levels row 1 offers it.
	let fillKeysReadingInnerScopes: Set<String>
	let fillParameters: [(fillKey: String, parameters: [SeamSignature.Hole.Field])]
	let dispatchers: [String]
	let builtClosures: [Closure]

	struct Closure: Equatable, Sendable {
		let label: String
		let rootDispatcherKey: String
		let carriedStructs: [BuiltClosure.CarriedStructRead]
	}

	/// Called with each call's observation as the tree writes its dispatchers, when set: by the node records hook in a test,
	/// never by the tool.
	@TaskLocal static var observer: TaskLocalFunction<@Sendable (FillLevelsObservation) -> Void>?

	/// `dispatcher` and `parameters`, what it takes, as text for meaning: every field but the names a call allocates
	/// (the dispatcher's function name, its targets' names, the names it takes carried structs under).
	static func projection(of dispatcher: ScopeGenerator.FillDispatcher, parameters: [SeamSignature.Hole.Field]) -> String {
		var parts = [
			dispatcher.key,
			dispatcher.enumType.asSource,
			dispatcher.returnType.asSource,
			"sendableFamily \(dispatcher.isSendableFamily)",
			"passUp \(dispatcher.takesPassUp)",
			"outer \(dispatcher.takesValuesOfOuterTypes)",
			"seam \(dispatcher.seamType?.asSource ?? "")",
			"innerScope \(dispatcher.innerScopeName ?? "")",
			"perRoute \(dispatcher.decidesPerRoute)",
			"builderStruct \(dispatcher.returnsBuilderStruct)",
			"carried \(dispatcher.carriedInnerScopes.map { "\($0.name): \($0.type.asSource)" }.joined(separator: ", "))",
			"parameters \(parameters.map(\.property.asSource).joined(separator: ", "))",
		]
		for dispatcherCase in dispatcher.cases {
			parts.append([
				"case \(dispatcherCase.name)",
				"target \(dispatcherCase.target.map { "\($0.key) passUp \($0.takesPassUp) reused \($0.reusedCarriedInnerScopes.map { "\($0.name): \($0.type.asSource)" })" } ?? "none")",
				"payload \(dispatcherCase.carriesPayload) forwarded \(dispatcherCase.hasForwardedValue) wrapperBuilder \(dispatcherCase.returnsWrapperBuilder)",
				"values \(dispatcherCase.values.map { $0.map(\.property.asSource).joined(separator: ", ") } ?? "none")",
				"fillCase \(dispatcherCase.isFillCase) carriedInnerKey \(dispatcherCase.carriedInnerKey?.spelling ?? "")",
				"boundLater \(dispatcherCase.labelsBoundLater.sorted())",
				"letChild \(dispatcherCase.isLetChild) carrierUse \(dispatcherCase.carrierUse.map { "\($0)" } ?? "none") deferred \(dispatcherCase.carriesDeferredFields)",
			].joined(separator: "; "))
		}
		return parts.joined(separator: "\n")
	}

	/// The ways node records' rows 1 and 3 for `call`, a node of `world`, differ from this observation of the tree's, or `nil`
	/// where node records refuse the call's levels.
	/// - Parameter enclosing: What the calls whose fills hold `call` declare, by key; no name reaches the comparison.
	func differences(fromRecordsOf call: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, enclosing: EnclosingFilledCalls) -> [String]? {
		let path = "\(self.call.asSource)"
		let innerScopes: FillInnerScopes
		let dispatchers: FillDispatchers
		do {
			innerScopes = try FillInnerScopes.of(call: call, in: world, seamTree: seamTree, enclosing: enclosing)
		} catch {
			return nil
		}
		dispatchers = FillDispatchers.of(call: call, in: world, fillParameters: fillParameters, innerScopes: innerScopes, enclosing: enclosing)
		var differences = [String]()
		// Fills are compared by case key: the tree declares them in the order it builds them, node records in the order of
		// the call's hole arguments.
		let recordFills = innerScopes.fills.map { fill in
			fillKeysReadingInnerScopes.contains(fill.fillKey) ? fill : FillInnerScopes.Fill(caseKey: fill.caseKey, fillKey: fill.fillKey, innerScopeParameters: [])
		}.sorted { $0.caseKey < $1.caseKey }
		differences += recordFills == fills.sorted(by: { $0.caseKey < $1.caseKey }) ? [] : ["\(path): fills’ inner scope levels \(recordFills) in node records, \(fills) in the tree"]
		let recordDispatchers = dispatchers.dispatchers.map { Self.projection(of: $0.dispatcher, parameters: $0.parameters) }
		differences += recordDispatchers == self.dispatchers ? [] : ["\(path): dispatchers\n\(recordDispatchers.joined(separator: "\n--\n"))\nin node records, the tree’s\n\(self.dispatchers.joined(separator: "\n--\n"))"]
		let recordClosures = dispatchers.builtClosures.map { Closure(label: $0.label, rootDispatcherKey: $0.rootDispatcherKey, carriedStructs: $0.carriedStructs) }
		differences += recordClosures == builtClosures ? [] : ["\(path): built closures \(recordClosures) in node records, \(builtClosures) in the tree"]
		return differences
	}
}

extension FillLevelsObservation {
	/// The ways node records' rows 1 and 3 differ from `observations`, the tree's of `world`'s calls: each observation is
	/// compared with every node of the world that calls a seam as its property and fills a builder, and one whose levels
	/// node records make must agree with it. A call no such node's levels are made for is not compared.
	static func differences(of observations: [FillLevelsObservation], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts & NodeRecordRouteFacts, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?) -> [String] {
		let filledCalls = (0..<Int32(world.declarationCount)).filter { declaration in
			world.scope(of: declaration).holeArguments.contains { holeArgument in
				switch holeArgument {
				case .fill:
					true
				case .passUp:
					false
				}
			}
		}
		// What each call's fills hold beneath them: its enclosing calls' fills and dispatchers, by key, and its own.
		var beneathByCall = [DeclarationID: EnclosingFilledCalls?]()
		func enclosing(_ call: DeclarationID) -> EnclosingFilledCalls? {
			var enclosing = EnclosingFilledCalls()
			for enclosingCall in EnclosingFilledCalls.calls(enclosing: call, in: world) {
				guard let beneath = beneath(enclosingCall) else { return nil }
				enclosing = beneath
			}
			return enclosing
		}
		func beneath(_ call: DeclarationID) -> EnclosingFilledCalls? {
			if let beneath = beneathByCall[call] {
				return beneath
			} else {
				let beneath = enclosing(call).flatMap { enclosing -> EnclosingFilledCalls? in
					let innerScopes: FillInnerScopes
					do {
						innerScopes = try FillInnerScopes.of(call: call, in: world, seamTree: seamTree, enclosing: enclosing)
					} catch {
						return nil
					}
					var fillNameByKey = [String: String]()
					for case let .fill(hole, _, _) in world.scope(of: call).holeArguments where !enclosing.declares(ScopeGenerator.fillKey(of: hole)) {
						fillNameByKey[ScopeGenerator.fillKey(of: hole)] = "fill \(ScopeGenerator.fillCaseKey(of: hole))"
					}
					let dispatchers = FillDispatchers.of(call: call, in: world, fillParameters: [], innerScopes: innerScopes, enclosing: enclosing)
					// The levels compared do not depend on where the call declares its functions, or on their attributes.
					let keys = Set(fillNameByKey.keys).union(dispatchers.dispatchers.map(\.key))
					return enclosing.enclosing(fillNameByKey: fillNameByKey, dispatchers: dispatchers.dispatchers.map(\.dispatcher), rootFunctionKeys: keys)
				}
				beneathByCall[call] = beneath
				return beneath
			}
		}
		var differences = [String]()
		for observation in observations {
			let compared = filledCalls.filter { world.property(of: $0) == observation.call }.compactMap { call in
				enclosing(call).flatMap { observation.differences(fromRecordsOf: call, in: world, seamTree: seamTree, enclosing: $0) }
			}
			// The first node's differences, where no node of the call agrees.
			differences += compared.contains(where: \.isEmpty) ? [] : compared.first ?? []
		}
		return differences
	}
}
