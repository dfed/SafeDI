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
	/// The claim of `declaration` as `seamCall` where it calls another module's seam (`TypeFactsConstruction.seamCall`), or is
	/// a fill's node built as such a call (`callsSeamPassingEveryBuilderUp(_:in:)`), which
	/// discharges stage 1's refusal of a construction other than an initializer, and its refusal of a call that passes
	/// builders where the call passes each builder up from the seam whose tree makes it (`ConstructionScope.HoleArgument.passUp`);
	/// `nil` for any other node, and for every node of a mock root's world, which builds every seam inline. Every other
	/// check of stage 1 still runs on it. A call that fills a place is claimed above it (`filledSeamCallClaim(of:in:filledCalls:)`). It
	/// discharges the refusal of a receive only if available too: the leaf receives only if available each parameter the
	/// seam takes so, which the call is passed `nil` for where `OnlyIfAvailableAnswers` finds it unavailable. The engine binds
	/// a call in place as a built place of its form, a wrapper of its function where the property is one (`InPlaceCall`),
	/// whose function takes the values the seam forwards, which the wrapper hands it.
	static func seamCallClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts) -> NodeRecordClaim? {
		guard !world.isMockWorld, callsSeamPassingEveryBuilderUp(declaration, in: world) else { return nil }
		// A call held in a wrapper, erased or not, or in a `@Sendable` function is bound as a built place of its form is, which
		// discharges what that form's claim does.
		let wrapperDischarges = (erasedClaim(of: declaration, in: world) ?? lazyClaim(of: declaration, in: world) ?? sendableClaim(of: declaration, in: world))?.discharges ?? []
		// A call that makes a member of a loop of builders again rebinds it before its guard (`seamCallRecord`'s
		// `loopRebindings`), which the engine spells where the call is (`TypeKeyBody.spelledInPlace(_:inClass:at:)`).
		return NodeRecordClaim(
			kind: .seamCall,
			// Every builder the call passes is passed up: a call that fills a place is claimed above (`filledSeamCallClaim(of:in:filledCalls:)`).
			discharges: Set<NodeRecordRefusal>([.construction, .fill, .onlyIfAvailable]).union(wrapperDischarges),
			refusals: [],
		)
	}

	/// Whether `declaration` is built as a call of another module's seam that fills none of its places (`callsSeam(_:in:)`).
	static func callsSeamPassingEveryBuilderUp(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		callsSeam(declaration, in: world) && !fillsAPlace(declaration, in: world)
	}

	/// Whether `declaration` is built as a call of another module's seam: a node whose construction is the call, or, once
	/// records of filled calls are on, a fill's node, which its call builds as the fill's tree builds it, a call of a seam
	/// too, which its scope says, claimed as such a call is, whether it passes the seam
	/// builders up from the levels the fill is handed or fills the seam's places (`filledSeamCallClaim(of:in:filledCalls:)`).
	static func callsSeam(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		switch world.construction(of: declaration) {
		case .seamCall:
			true
		case .fill:
			NodeRecordsObservation.recordsFilledCalls(inMockWorld: world.isMockWorld) && world.scope(of: declaration).seamCall != nil
		case .initializer, .handWrittenMock, .publicMockCall, .constructionFunction:
			false
		}
	}

	/// The record of `declaration`'s place, a node of kind `seamCall`, in any form: a call the engine spells where its place is
	/// written (`InPlaceCall`), whose function begins with the call's guard line (`CallFields.leadingStatement`) and builds
	/// `children` after it (after `loopRebindings`, the members of a loop of builders it makes again, before it), and whose construction calls the seam's tier's initializer (the scope's instantiable is the
	/// seam's leaf) with `builtByInitializerRecord`'s arguments and, where the call passes builders up, the member of the
	/// struct it passes each (`SeamCallRoutes`). Its `text` is empty: the engine spells the call from the record.
	/// - Parameters:
	///   - sitePath: The path the call is placed at, where it is placed once for each path (`SeamCallRoutes.callsPlacedPerPath`).
	///   - answers: Which of the parameters the call's leaf receives only if available the call is passed `nil` for.
	///   - lazilyInstantiatedInstanceProperties: The by-value properties the call passes as the instance of a lazily
	///     instantiated property declared above it.
	/// - Throws: `NodeRecordRefusal.fill` where the call passes a builder up that `routes` holds no one read for.
	static func seamCallRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts,
		routes: SeamCallRoutes,
		sitePath: [Property]?,
		answers: OnlyIfAvailableAnswers,
		lazilyInstantiatedInstanceProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		loopRebindings: [GeneratedCode],
		children: [GeneratedCode],
	) throws(NodeRecordRefusal) -> AliasPlaceRecord {
		let scope = world.scope(of: declaration)
		let construction = try builtByInitializerRecord(of: declaration, variant: variant, in: world, unavailableProperties: answers.unavailableProperties(of: variant), lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties.union(answers.rootWrappersInstancesRead(by: variant)), alwaysDeclaresFunction: true, typesDeclaredEscaping: typesDeclaredEscaping, children: [])
		var arguments = construction.arguments
		// A value the call is forwarded is its function's parameter, and a label the function binds again before its guard
		// (`loopRebindings`), as a call that passes its own builder binds that builder, is that binding: no declaration
		// outside the function answers either.
		let labelsBoundAgain = Set(loopRebindings.compactMap { $0.placeRecord?.boundProperty.label })
		var reads = construction.arguments.filter { read in !construction.forwardedProperties.contains { $0.label == read.label } && !labelsBoundAgain.contains(read.label) }
		var argumentValues = [Int: ValuePath]()
		var closureArguments = [ClosureArgumentEntry]()
		// A call that passes nothing up passes no builder: the tier's builders take what the seam's tree builds.
		for builder in scope.holeArguments.isEmpty ? [] : scope.seamCall?.calledBuilders.builders ?? [] {
			let label = builder.generatedOnlyArgumentLabel
			guard let passedUp = routes.read(passedUpBy: declaration, at: sitePath, to: builder) else {
				// A builder whose member each parent binds a closure over before the call's place is what that closure returns.
				if let readsByParent = routes.readsByParent(passedUpBy: declaration, to: builder), let property = world.property(of: declaration), let firstRead = readsByParent.min(by: { $0.key < $1.key })?.value {
					argumentValues[arguments.count] = .spliced([.text("\(SeamCallRoutes.passedUpName(of: builder, byCallBuiltAs: property))()")])
					arguments.append(PlaceRead(argumentLabel: label, label: label, property: Property(label: label, typeDescription: .void(.tuple)), source: .spelledArgument(label), staysOutsideSendableFunctions: !firstRead.isSendable))
					closureArguments.append(ClosureArgumentEntry(label: label, value: .passedOn(firstRead.read)))
					continue
				}
				// A builder of places only if available that no route passes up, as in a root, which has no builder to pass, is
				// handed the levels built from a builder that returns `nil`, as the tree hands it (`LevelsWithoutScope`).
				guard let calledBuilders = scope.seamCall?.calledBuilders, builder.enumKey.holeType.builtType.isOptional, !routes.passesUpUnreadStruct(declaration, to: builder) else { throw NodeRecordRefusal.fill }
				argumentValues[arguments.count] = .spliced([.text(ScopeGenerator.LevelsWithoutScope.passingNil(toLevelOf: builder.enumKey, scopeEnums: calledBuilders.scopeEnums).value)])
				arguments.append(PlaceRead(argumentLabel: label, label: label, property: Property(label: label, typeDescription: .void(.tuple)), source: .spelledArgument(label), staysOutsideSendableFunctions: true))
				closureArguments.append(ClosureArgumentEntry(label: label, value: .passingNil(builder.enumKey)))
				continue
			}
			let structRead = passedUp.structRead(argumentLabel: label)
			// The struct itself is the read, spelled from its nearest declaration, as any read is: a member call at the top of
			// the call's own function may bind it there (`memberCallPlaces(seamHoles:at:readingInstancesOf:)`).
			if let value = passedUp.read.member.value(reading: structRead, caseName: passedUp.read.caseName) {
				argumentValues[arguments.count] = value
			}
			arguments.append(structRead)
			closureArguments.append(ClosureArgumentEntry(label: label, value: .passedOn(passedUp.read)))
			if !reads.contains(where: { $0.label == passedUp.structName }) {
				reads.append(passedUp.structRead(argumentLabel: passedUp.structName))
			}
		}
		var record = BuiltPlaceRecord(
			property: construction.property,
			isErased: construction.isErased,
			concreteType: construction.concreteType,
			isExtension: construction.isExtension,
			target: .initializer(construction.concreteType),
			arguments: arguments,
			forwardedProperties: construction.forwardedProperties,
			cycleParameters: [],
			callCycleArguments: [],
			functionName: construction.functionName,
			isSendable: construction.isSendable,
			typesDeclaredEscaping: typesDeclaredEscaping,
			lineEnd: "",
			hasFunction: true,
			children: [],
			node: PlanNode(),
		)
		if !argumentValues.isEmpty {
			record.argumentValues = argumentValues
		}
		// Never `nil`: the node is of kind `seamCall` (`seamCallClaim(of:in:)`), whose construction is a call of the seam.
		record.callFields = CallFields(leadingStatement: scope.seamCall?.callGuard(for: construction.concreteType), closureArguments: closureArguments)
		var alias = AliasPlaceRecord(property: construction.property, fulfillingProperty: nil, text: "", reads: reads)
		alias.declaredFunctionNames = [construction.functionName]
		// A call that makes a member of a loop of builders again rebinds it before the seam's guard, as the tree writes it.
		alias.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: loopRebindings, statementsAfterLeadingStatement: children)
		return alias
	}

	/// The bindings the body of `parent` writes before the place of the call `declaration` where the call reads a builder's
	/// member from the struct each parent binds (`SeamCallRoutes.readsByParent(passedUpBy:to:)`): for each such builder, the
	/// closure that returns the member of the struct this parent's edge hands it, under the one name the call reads.
	static func passedUpPlacesOnEdge(to declaration: DeclarationID, from parent: DeclarationID, in world: some NodeRecordVariantFacts, routes: SeamCallRoutes) -> [GeneratedCode] {
		passedUpPlaces(to: declaration, in: world) { builder in routes.readsByParent(passedUpBy: declaration, to: builder)?[parent] }
	}

	/// The bindings the body around the place of the filled call `declaration` at `sitePath` writes before it, where the
	/// call is placed once for each path and each path passes a builder another struct (`SeamCallRoutes.callsPlacedPerPath`).
	static func passedUpPlaces(to declaration: DeclarationID, at sitePath: [Property], in world: some NodeRecordVariantFacts, routes: SeamCallRoutes) -> [GeneratedCode] {
		passedUpPlaces(to: declaration, in: world) { builder in routes.readOnPath(passedUpByFilledCall: declaration, at: sitePath, to: builder) }
	}

	/// For each builder of the call `declaration` that `read` answers, the closure that returns the member it reads, under
	/// the one name the call reads. A closure, since each place names its own case and values, and only the call reads it.
	private static func passedUpPlaces(to declaration: DeclarationID, in world: some NodeRecordVariantFacts, read: (SeamSignature.Builder) -> SeamCallRoutes.PassedUp?) -> [GeneratedCode] {
		let scope = world.scope(of: declaration)
		guard let property = world.property(of: declaration) else { return [] }
		var places = [GeneratedCode]()
		for builder in scope.holeArguments.isEmpty ? [] : scope.seamCall?.calledBuilders.builders ?? [] {
			guard let read = read(builder) else { continue }
			let name = SeamCallRoutes.passedUpName(of: builder, byCallBuiltAs: property)
			let line = "let \(name) = { \(read.isSendable ? "@Sendable in " : "")\(read.read.member.spelled(on: read.structName, caseName: read.read.caseName)) }"
			let closureType = TypeDescription.closure(arguments: [], isAsync: false, doesThrow: false, returnType: builder.parameterType)
			let record = AliasPlaceRecord(property: Property(label: name, typeDescription: read.isSendable ? closureType.asSendableFunction : closureType), fulfillingProperty: nil, text: line, reads: [read.structRead(argumentLabel: read.structName)])
			places.append(.place(PlacePlan(code: .text("\(line)\n"), record: .alias(record))))
		}
		return places
	}
}

/// How a seam's own tree passes its builders' structs up to the seams it calls (`SeamSignature.callRoutes`): for each node
/// that calls a seam and each builder of that seam, the read of the struct it passes, where every path from the root to the
/// node passes the same one, or else each path's read, for a node placed once for each path (`callsPlacedPerPath`). Empty
/// for a tree that is no seam's, whose calls pass nothing up.
struct SeamCallRoutes: Sendable {
	init() {
		readsByCall = [:]
		readsByCallPath = [:]
		callsPlacedPerPath = []
		callsPassingUpUnreadStructs = []
		readsByParentByCall = [:]
		callsReadByEachParent = []
		firstReadByFilledCallPlacedPerPath = [:]
	}

	/// The routes of `seamTree`, whose world is `world`.
	init(world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts & TypeFactsWorld, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree) {
		if seamTree.callRoutes.isEmpty {
			self.init()
		} else {
			self.init(world: world, callRoutes: seamTree.callRoutes, seamHoles: seamTree.makeSeamHoles())
		}
	}

	/// The routes `callRoutes` of a tree whose holes are `seamHoles` and whose world is `world`: a seam's own tree, or a
	/// public mock root's, whose calls of other modules' public mocks pass up the members of the root's own struct as a
	/// seam's calls pass up its builders' (`NodeRecords.publicMockCallInputs`).
	init(world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts & TypeFactsWorld, callRoutes: [SeamSignature.CallRoute], seamHoles: SeamHoles) {
		var readsByPathByCall = [Call: [[Property]: PassedUp?]]()
		var callsInWalkOrder = [Call]()
		// The calls whose case is nested in another's, whose route binds payloads before the scopes that lead to them.
		var nestedCalls = Set<Call>()
		var callsClosedOnByCall = [Call: Set<Call>]()
		let holdsCycle = (0..<DeclarationID(world.declarationCount)).contains(where: world.isOnCycle)
		var follower = SitePathFollower(world: world)
		for callRoute in callRoutes where !callRoute.reentersEnclosingFill {
			// The node at the end of the route's path: each step the child of the step before built as the step's property, or
			// the fill of a call whose site's path inside the called seam, then the hole's property, the path names next.
			guard let (declaration, fillsEntered) = follower.follow(callRoute.sitePath), declaration != world.rootDeclaration,
			      let calledBuilder = world.scope(of: declaration).calledBuilders?.builders.first(where: { $0.enumKey == callRoute.innerKey })
			else { continue }
			// A call whose case is nested in another's reads the struct the member of the last case on its route returns, whose
			// payloads the records of the scopes on the route bind before them (`SeamHoles.bindsPayloads`). One that fulfills a
			// fill is handed the struct of the fill's own level itself (`fillLevelStruct(of:)`).
			let calledType = world.scope(of: declaration).instantiable.concreteInstantiable
			// A call built in a `Sendable` wrapper's function reads the struct only where the member call at the top of that
			// function binds it (`SeamHoles.memberCallsInsideFunction(at:)`); one bound outside it would be read across the
			// function, which node records leave to the tree.
			let read: PassedUp? = if callRoute.handsFillLevelStruct {
				Self.fillLevelStruct(of: callRoute).flatMap { level in
					guard !NodeRecords.isBuiltInSendableFunction(declaration, in: world) || seamHoles.memberCallsInsideFunction(at: callRoute.sitePath).contains(where: { $0.bindingName == level.label }) else { return nil }
					return PassedUp(read: PassedOnRead(calledType: calledType, builderLabel: calledBuilder.label, structType: level.typeDescription, caseName: callRoute.caseName, member: .wholeStruct), structName: level.label, isSendable: false)
				}
			} else {
				seamHoles.routeCase(at: callRoute.sitePath, innerKey: callRoute.innerKey).flatMap { routeCase in
					(routeCase.passedUpStruct ?? routeCase.fillLevelStruct).map { passedUpStruct in
						PassedUp(
							read: PassedOnRead(calledType: calledType, builderLabel: calledBuilder.label, structType: passedUpStruct.type, caseName: passedUpStruct.caseName, member: passedUpStruct.member),
							structName: passedUpStruct.name,
							isSendable: passedUpStruct.isSendable,
						)
					}
				}
			}
			let call = Call(declaration: declaration, innerKey: callRoute.innerKey)
			if !callRoute.route.isEmpty {
				nestedCalls.insert(call)
			}
			if readsByPathByCall[call] == nil {
				callsInWalkOrder.append(call)
			}
			readsByPathByCall[call, default: [:]][callRoute.sitePath] = read
			// A call inside a fill of a call that is built alike closes on that call, whose record it is written from, where the
			// world holds a cycle (`NodeRecords.TwinsOnPath`).
			for entered in fillsEntered where holdsCycle && entered.call != declaration && world.cycle(of: entered.call) == world.cycle(of: declaration) {
				callsClosedOnByCall[call, default: []].insert(Call(declaration: entered.call, innerKey: callRoute.innerKey))
			}
		}
		// Reads stand for the node only where a route with a read reaches it along every path from the root. One read stands
		// for every path where each path passes the same struct and the call's case is nested in no other's. Otherwise the
		// node is placed once for each path, which reads its own path's struct: two paths that pass two structs pass two
		// members, and the payloads a scope on a nested call's route binds are named by its path. A path through a fill a
		// call passes by name, which an enclosing call already declares, is not counted: the tree builds the fill once, in
		// that call's function (`TypeFactsWorld.isReenteredFill(from:edgeIndex:)`).
		let pathCounts = Self.pathCounts(in: world)
		var readsByCall = [Call: PassedUp]()
		var readsByCallPath = [CallPath: PassedUp]()
		var callsPlacedPerPath = Set<DeclarationID>()
		var readsByParentByCall = [Call: [DeclarationID: PassedUp]]()
		var firstReadByFilledCallPlacedPerPath = [Call: PassedUp]()
		var callsPassingUpUnreadStructs = Set<Call>()
		for call in callsInWalkOrder {
			let readsByPath = readsByPathByCall[call, default: [:]]
			let reads = readsByPath.values.compactMap(\.self)
			guard reads.count == readsByPath.count, let firstRead = reads.first else {
				callsPassingUpUnreadStructs.insert(call)
				continue
			}
			let isReachedOnCountedPaths = readsByPath.count == pathCounts[Int(call.declaration)]
			if isReachedOnCountedPaths, readsByPath.count == 1 || !nestedCalls.contains(call) && reads.allSatisfy({ $0 == firstRead }) {
				readsByCall[call] = firstRead
			} else if !isReachedOnCountedPaths || Self.fillsPlaces(call.declaration, in: world), let readsByParent = Self.readsByParent(of: call.declaration, readsByPath: readsByPath, following: &follower, in: world) {
				// Where cycles reach the node on more paths than the world counts, since the tree closes a cycle only on a type
				// above it on that path, the node's one place cannot be placed once for each path. Each path's struct is its last
				// edge's, the parent's own: each parent binds it before the node's place (`passedUpPlacesOnEdge(to:from:in:routes:)`).
				// A call that fills places is laid out once whatever the paths that reach it, so its parents bind it too.
				readsByParentByCall[call] = readsByParent
			} else if isReachedOnCountedPaths {
				callsPlacedPerPath.insert(call.declaration)
				for (sitePath, read) in readsByPath {
					readsByCallPath[CallPath(call: call, sitePath: sitePath)] = read
				}
				if Self.fillsPlaces(call.declaration, in: world), let firstPath = readsByPath.keys.min(by: { $0.lexicographicallyPrecedes($1) }), let read = readsByPath[firstPath] {
					firstReadByFilledCallPlacedPerPath[call] = read
				}
			} else {
				callsPassingUpUnreadStructs.insert(call)
			}
		}
		let callsReadByParents = Self.callsReadByParentsForCallsClosingOnThem(callsClosedOnByCall: callsClosedOnByCall, readsByCall: readsByCall)
		for call in callsInWalkOrder where callsReadByParents.contains(call) && readsByCall[call] != nil {
			if let readsByParent = Self.readsByParent(of: call.declaration, readsByPath: readsByPathByCall[call, default: [:]], following: &follower, in: world) {
				readsByCall[call] = nil
				readsByParentByCall[call] = readsByParent
			}
		}
		self.callsPassingUpUnreadStructs = callsPassingUpUnreadStructs
		self.readsByCall = readsByCall
		self.readsByCallPath = readsByCallPath
		self.callsPlacedPerPath = callsPlacedPerPath
		self.readsByParentByCall = readsByParentByCall
		callsReadByEachParent = Set(readsByParentByCall.keys.map(\.declaration))
		self.firstReadByFilledCallPlacedPerPath = firstReadByFilledCallPlacedPerPath
	}

	/// The calls that close on one another (`callsClosedOnByCall`) and are handed different structs. A call that closes on
	/// another is written from that call's record, so each parent binds its own struct's member before the call's place
	/// (`passedUpPlacesOnEdge(to:from:in:routes:)`), and the one record reads the name each binds. A call joined to one of
	/// them through another reads that name too. Each pair is read once from either call.
	private static func callsReadByParentsForCallsClosingOnThem(callsClosedOnByCall: [Call: Set<Call>], readsByCall: [Call: PassedUp]) -> Set<Call> {
		var callsJoinedByCall = [Call: Set<Call>]()
		var callsReadByParents = Set<Call>()
		for (call, callsClosedOn) in callsClosedOnByCall {
			GenerationWork.record(callsClosedOn.count, by: .joiningReadsOfCallsClosedOn)
			for closedOn in callsClosedOn {
				callsJoinedByCall[call, default: []].insert(closedOn)
				callsJoinedByCall[closedOn, default: []].insert(call)
				if readsByCall[call] != readsByCall[closedOn] {
					callsReadByParents.formUnion([call, closedOn])
				}
			}
		}
		var pending = Array(callsReadByParents)
		while let call = pending.popLast() {
			for joined in callsJoinedByCall[call, default: []] where callsReadByParents.insert(joined).inserted {
				pending.append(joined)
			}
		}
		return callsReadByParents
	}

	/// Whether the call `declaration` makes fills some place of the seam it calls.
	private static func fillsPlaces(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		world.scope(of: declaration).holeArguments.contains { argument in
			switch argument {
			case .fill:
				true
			case .passUp:
				false
			}
		}
	}

	/// The struct each parent of `declaration` hands the call along every route through its edge to it, where every parent
	/// of the world has routes through its edge and they read one struct; `nil` otherwise.
	private static func readsByParent<World: NodeRecordVariantFacts & NodeRecordWorldCounts & TypeFactsWorld>(of declaration: DeclarationID, readsByPath: [[Property]: PassedUp?], following follower: inout SitePathFollower<World>, in world: World) -> [DeclarationID: PassedUp]? {
		var readsByParent = [DeclarationID: PassedUp]()
		for (sitePath, read) in readsByPath {
			guard let read, let last = sitePath.last, let parent = follower.follow(Array(sitePath.dropLast()))?.declaration,
			      world.edges(from: parent).contains(where: { $0 == declaration && world.property(of: $0) == last })
			else { return nil }
			if let earlier = readsByParent[parent] {
				guard earlier == read else { return nil }
			} else {
				readsByParent[parent] = read
			}
		}
		guard Set(readsByParent.keys) == Set(world.parents(of: declaration).map(\.parent)) else { return nil }
		return readsByParent
	}

	/// The struct of the fill's own level that `callRoute`, the route of a call that fulfills a fill
	/// (`SeamSignature.CallRoute.handsFillLevelStruct`), hands the call, as the seam's tree spells it
	/// (`ScopeGenerator.SeamHoles`' route case's `memberCall`): the inner scope the fill is handed, or, where the fill's case
	/// carries none, the struct the last member on the route returns, bound under its name. `nil` where the route makes
	/// neither.
	private static func fillLevelStruct(of callRoute: SeamSignature.CallRoute) -> Property? {
		if let innerScope = callRoute.route.last?.innerScope {
			Property(label: innerScope.name, typeDescription: innerScope.enumType)
		} else {
			(callRoute.routeMembers.last ?? nil).map { Property(label: $0.bindingName, typeDescription: $0.levelType) }
		}
	}

	/// Follows call routes' paths from the root of `world`, each node's edges read once for all of them: the paths of one seam
	/// lead through the same calls, so a scan of a call's edges for each would grow with the calls times their places.
	private struct SitePathFollower<World: NodeRecordVariantFacts & NodeRecordWorldCounts & TypeFactsWorld> {
		init(world: World) {
			self.world = world
		}

		/// The node `sitePath`, a call route's path from the seam's root, ends on, each fill's node the way passes through, with
		/// its key, the call that passes it and how many of the path's properties lead to that call; `nil` where the path names
		/// no node's way. A step is the way to a fill, where the fill's whole way matches: the site's path inside the seam the
		/// fill's call calls (`TypeFactsWorld.sitePathLabels(ofFill:)`), then the hole's property, which the fill's node is
		/// built as; else an edge's property.
		mutating func follow(_ sitePath: [Property]) -> (declaration: DeclarationID, fillsEntered: [EnteredFill])? {
			var declaration = world.rootDeclaration
			var position = sitePath.startIndex
			var fillsEntered = [EnteredFill]()
			while position < sitePath.endIndex {
				let edges = edges(from: declaration)
				let fill = edges.fillsByFirstLabel[sitePath[position].label]?.first { fill in
					sitePath.endIndex - position > fill.labels.count
						&& zip(fill.labels, sitePath[position...]).allSatisfy { $0.0 == $0.1.label }
						&& fill.property == sitePath[position + fill.labels.count]
				}
				if let fill {
					fillsEntered.append(EnteredFill(fill: fill.node, key: fill.key, call: declaration, callPathLength: position - sitePath.startIndex))
					declaration = fill.node
					position += fill.labels.count + 1
				} else {
					guard let child = edges.childByProperty[sitePath[position]] else { return nil }
					declaration = child
					position += 1
				}
			}
			GenerationWork.record(sitePath.count, by: .followingSitePathsOfCalls)
			return (declaration, fillsEntered)
		}

		/// Whether the way of `sitePath` enters a fill that a call above it on the way already declares under the same key. The
		/// keys the calls on a way pass are gathered once for every path that begins with those calls.
		mutating func reentersFill(_ sitePath: [Property]) -> Bool {
			var keysAbove = 0
			for entered in follow(sitePath)?.fillsEntered ?? [] {
				if gatheredKeys[keysAbove].contains(entered.key) {
					return true
				} else {
					keysAbove = gather(keysAbove, andThoseOf: entered.call)
				}
			}
			return false
		}

		/// A fill on a path's way.
		struct EnteredFill {
			let fill: DeclarationID
			let key: Int32
			let call: DeclarationID
			let callPathLength: Int
		}

		private struct Gathering: Hashable {
			let keysAbove: Int
			let call: DeclarationID
		}

		private struct Fill {
			let node: DeclarationID
			let key: Int32
			let labels: [String]
			let property: Property
		}

		private struct Edges {
			/// The first child built as each property.
			var childByProperty = [Property: DeclarationID]()
			/// The fills of the node's call by the first label of their ways, each label's in the order of the world's fills:
			/// where two fills' whole ways both match, the fill with the lower index is taken, an order the world fixes.
			var fillsByFirstLabel = [String: [Fill]]()
		}

		private let world: World
		private var edgesByDeclaration = [DeclarationID: Edges]()
		/// The keys of the fills of the calls on a way, none first.
		private var gatheredKeys: [Set<Int32>] = [[]]
		private var gatheredKeysByGathering = [Gathering: Int]()

		/// The position in `gatheredKeys` of the keys at `keysAbove` with those of the fills `call` passes.
		private mutating func gather(_ keysAbove: Int, andThoseOf call: DeclarationID) -> Int {
			let gathering = Gathering(keysAbove: keysAbove, call: call)
			if let gathered = gatheredKeysByGathering[gathering] {
				return gathered
			} else {
				let keys = world.fillIndices(ofEdgesIn: world.edges(from: call).indices).map { world.fill($0).key }
				gatheredKeys.append(gatheredKeys[keysAbove].union(keys))
				GenerationWork.record(gatheredKeys[gatheredKeys.count - 1].count, by: .followingSitePathsOfCalls)
				gatheredKeysByGathering[gathering] = gatheredKeys.count - 1
				return gatheredKeys.count - 1
			}
		}

		private mutating func edges(from declaration: DeclarationID) -> Edges {
			if let edges = edgesByDeclaration[declaration] {
				edges
			} else {
				readEdges(from: declaration)
			}
		}

		private mutating func readEdges(from declaration: DeclarationID) -> Edges {
			let targets = world.edges(from: declaration)
			var edges = Edges()
			for child in targets {
				guard let property = world.property(of: child), edges.childByProperty[property] == nil else { continue }
				edges.childByProperty[property] = child
			}
			// `targets` holds the node's edges at their positions among the world's, which a fill's edge names.
			for index in world.fillIndices(ofEdgesIn: targets.indices) {
				let fill = world.fill(index)
				let node = targets[Int(fill.edge)]
				let labels = world.sitePathLabels(ofFill: index)
				guard let property = world.property(of: node) else { continue }
				edges.fillsByFirstLabel[labels.first ?? property.label, default: []].append(Fill(node: node, key: fill.key, labels: labels, property: property))
			}
			GenerationWork.record(targets.count, by: .followingSitePathsOfCalls)
			edgesByDeclaration[declaration] = edges
			return edges
		}
	}

	/// The paths of the places and calls of `seamRoot`'s signature whose routes enter a fill that a call above it on the
	/// route already took by one of its own (`SeamSiteWalk`): the seam's tree calls the function that call declares there
	/// and writes nothing beneath, so nothing it binds is read on the route. One walk per route that enters two fills whose
	/// levels are bound outside them.
	static func sitePathsReenteringFills(of seamRoot: ScopeGenerator.SeamRoot, in makeWorld: () -> TypeFactsGraph) -> Set<[Property]> {
		func entersTwoFills(_ route: [SeamSignature.Hole.RouteStep]) -> Bool {
			var isInFill = false
			for step in route where step.leadsIntoFill && step.innerScope == nil {
				guard !isInFill else { return true }
				isInFill = true
			}
			return false
		}
		let sitePaths = seamRoot.callRoutes.filter { !$0.reentersEnclosingFill && entersTwoFills($0.route) }.map(\.sitePath)
			+ seamRoot.signature.holes.filter { $0.innerSeamType == nil && ($0.enumPlace.map { entersTwoFills($0.route) } ?? false) }.map(\.sitePath)
		guard !sitePaths.isEmpty else { return [] }
		var follower = SitePathFollower(world: makeWorld())
		return Set(sitePaths.filter { follower.reentersFill($0) })
	}

	/// A route of the seam's calls that passes through a fill's node: its index among the seam's call routes, and how many
	/// of its path's properties lead to the call that passes the fill.
	struct RouteThroughFill: Sendable {
		let routeIndex: Int
		let callPathLength: Int
	}

	/// The routes of `seamTree`'s calls whose paths pass through each fill's node of `world`, in the order of the routes: one
	/// walk per route, made once for the world.
	static func callRoutesThroughFills(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & TypeFactsWorld, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree) -> [DeclarationID: [RouteThroughFill]] {
		var routesByFill = [DeclarationID: [RouteThroughFill]]()
		var follower = SitePathFollower(world: world)
		for (routeIndex, callRoute) in seamTree.callRoutes.enumerated() where !callRoute.reentersEnclosingFill {
			for entered in follower.follow(callRoute.sitePath)?.fillsEntered ?? [] {
				routesByFill[entered.fill, default: []].append(RouteThroughFill(routeIndex: routeIndex, callPathLength: entered.callPathLength))
			}
		}
		return routesByFill
	}

	/// The structs the seam's tree binds outside a fill that the calls `routes` lead to, beneath the fill, pass a member of up
	/// (`SeamHoles.RouteCase.passedUpStruct`), in the order of their names. The tree binds each where the route's last
	/// member is called, at or above the call that passes the fill, or reads the builder the seam's initializer takes, and
	/// the fill's code captures it there: the fill's body, laid out alone, declares each around it as it does the caller's
	/// declarations it reads (`FilledCallRecords.Fill.callerDeclarations`). A struct of the fill's own level is the fill's
	/// parameter instead (`FillInnerScopes`). One binding name is one struct of one type, which the tree binds once.
	static func structsBoundOutside(by routes: [RouteThroughFill], seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree, seamHoles: SeamHoles) -> [Property] {
		var structs = Set<Property>()
		for route in routes {
			let callRoute = seamTree.callRoutes[route.routeIndex]
			guard (callRoute.routeMembers.last ?? nil).map({ $0.bindingPathLength <= route.callPathLength }) ?? true else { continue }
			// A call that fulfills a fill is handed the struct of the fill's own level, which is bound outside the fill only where
			// the fill's case carries no inner scope, which the fill would be handed (`fillLevelStruct(of:)`).
			if callRoute.handsFillLevelStruct {
				guard callRoute.route.last?.innerScope == nil, let level = fillLevelStruct(of: callRoute) else { continue }
				structs.insert(level)
			} else if let passedUpStruct = seamHoles.routeCase(at: callRoute.sitePath, innerKey: callRoute.innerKey)?.passedUpStruct {
				structs.insert(Property(label: passedUpStruct.name, typeDescription: passedUpStruct.type))
			}
		}
		return structs.sorted { ($0.label, $0.typeDescription.asSource) < ($1.label, $1.typeDescription.asSource) }
	}

	/// The read of the struct `declaration`'s call passes `builder` of the seam it calls: where the call is placed once for
	/// each path, the read of the path at `sitePath`; else the one read that stands for every path to the node; `nil` where
	/// neither stands.
	func read(passedUpBy declaration: DeclarationID, at sitePath: [Property]?, to builder: SeamSignature.Builder) -> PassedUp? {
		let call = Call(declaration: declaration, innerKey: builder.enumKey)
		return sitePath.flatMap { readsByCallPath[CallPath(call: call, sitePath: $0)] } ?? readsByCall[call]
	}

	/// The seam calls placed once for each path the tree reaches them along, each reading its own path's struct.
	let callsPlacedPerPath: Set<DeclarationID>

	/// The struct the path at `sitePath` hands the filled call `declaration` for `builder`, where each path hands another.
	func readOnPath(passedUpByFilledCall declaration: DeclarationID, at sitePath: [Property], to builder: SeamSignature.Builder) -> PassedUp? {
		let call = Call(declaration: declaration, innerKey: builder.enumKey)
		return firstReadByFilledCallPlacedPerPath[call] == nil ? nil : readsByCallPath[CallPath(call: call, sitePath: sitePath)]
	}

	/// Whether some route hands the call `declaration` a struct for `builder` that none of the reads above stands for: the
	/// call is refused, never passed `nil` in its place.
	func passesUpUnreadStruct(_ declaration: DeclarationID, to builder: SeamSignature.Builder) -> Bool {
		callsPassingUpUnreadStructs.contains(Call(declaration: declaration, innerKey: builder.enumKey))
	}

	/// The struct each parent of `declaration` binds for the call's `builder`, by parent, where the struct follows the
	/// parent's edge rather than the path (`passedUpPlacesOnEdge(to:from:in:routes:)`); `nil` otherwise.
	func readsByParent(passedUpBy declaration: DeclarationID, to builder: SeamSignature.Builder) -> [DeclarationID: PassedUp]? {
		readsByParentByCall.isEmpty ? nil : readsByParentByCall[Call(declaration: declaration, innerKey: builder.enumKey)]
	}

	/// Whether some builder of the call `declaration` makes is read from the struct each parent binds before its place.
	func isReadByEachParent(_ declaration: DeclarationID) -> Bool {
		callsReadByEachParent.contains(declaration)
	}

	/// The member the filled call `declaration` passes `builder` where the call's record, which is one for every path, reads
	/// it by the name each place of the call binds before it (`passedUpName(of:byCallBuiltAs:)`): the first parent's, or the
	/// first path's; `nil` where one read stands for every path, or the call passes nothing up.
	func firstReadBoundBeforeFilledCall(_ declaration: DeclarationID, to builder: SeamSignature.Builder) -> PassedUp? {
		let call = Call(declaration: declaration, innerKey: builder.enumKey)
		return readsByParentByCall[call]?.min { $0.key < $1.key }?.value ?? firstReadByFilledCallPlacedPerPath[call]
	}

	/// The name each parent of the call binds the closure over the member it passes `builder` under, before the call's place.
	static func passedUpName(of builder: SeamSignature.Builder, byCallBuiltAs property: Property) -> String {
		"\(builder.generatedOnlyArgumentLabel)_\(property.label)_passedUp"
	}

	private struct Call: Hashable {
		let declaration: DeclarationID
		let innerKey: SeamSignature.ScopeEnum.Key
	}

	/// The member a call passes up, and the name the seam's tree binds the struct it is called on under.
	struct PassedUp: Equatable, Sendable {
		let read: PassedOnRead
		let structName: String
		/// Whether the struct is of a builder's `@Sendable` family, whose structs are `Sendable`
		/// (`SeamSignature.ScopeEnum.Key.isSendable`), as a hole site's struct is where its place is built by a `Sendable`
		/// builder (`HoleSiteReads`).
		let isSendable: Bool

		/// The read of the struct, passed as `argumentLabel`: one a `@Sendable` function may capture only where the struct
		/// is `Sendable`.
		func structRead(argumentLabel: String) -> PlaceRead {
			PlaceRead(argumentLabel: argumentLabel, label: structName, property: Property(label: structName, typeDescription: read.structType), source: .binding(label: structName), staysOutsideSendableFunctions: !isSendable)
		}
	}

	private struct CallPath: Hashable {
		let call: Call
		let sitePath: [Property]
	}

	private let readsByCall: [Call: PassedUp]
	private let callsPassingUpUnreadStructs: Set<Call>
	private let readsByCallPath: [CallPath: PassedUp]
	private let readsByParentByCall: [Call: [DeclarationID: PassedUp]]
	private let callsReadByEachParent: Set<DeclarationID>
	private let firstReadByFilledCallPlacedPerPath: [Call: PassedUp]

	/// How many paths reach each declaration from the root, counting each up to `Int.max`, along every edge but those
	/// that close a cycle: an edge to a declaration on the path from the root to its parent, which the walk in edge order
	/// meets as it builds that declaration. A closing call places nothing (`holesPlacedOnSeveralPaths`): it calls the
	/// function of the place above it, whose text every level of the cycle shares, and the tree hands each level's call the
	/// same struct. A fill of a case that an earlier fill of the same call generates places nothing either
	/// (`SeamSiteWalk`), so no route leads through it. Every declaration's parents along the other edges are counted before it.
	private static func pathCounts(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts & TypeFactsWorld) -> [Int] {
		// The edges that place nothing, by parent and position among its edges: those that close a cycle, from a walk in edge
		// order from the root, and the fills of a case an earlier fill of the call generates.
		var placesNothing = Set<EdgePosition>()
		var isOnPath = [Bool](repeating: false, count: world.declarationCount)
		var isWalked = [Bool](repeating: false, count: world.declarationCount)
		var path = [(declaration: DeclarationID, next: Int)]()
		isOnPath[Int(world.rootDeclaration)] = true
		isWalked[Int(world.rootDeclaration)] = true
		path.append((world.rootDeclaration, 0))
		while let (declaration, next) = path.last {
			let edges = world.edges(from: declaration)
			guard next < edges.count else {
				isOnPath[Int(declaration)] = false
				path.removeLast()
				continue
			}
			path[path.count - 1].next += 1
			let child = edges[edges.startIndex + next]
			if isOnPath[Int(child)] {
				placesNothing.insert(EdgePosition(parent: declaration, position: next))
			} else if !isWalked[Int(child)] {
				isWalked[Int(child)] = true
				isOnPath[Int(child)] = true
				path.append((child, 0))
			}
		}
		for declaration in 0..<Int32(world.declarationCount) {
			let holes = world.scope(of: declaration).holeArguments.compactMap { argument in
				switch argument {
				case let .fill(hole, _, _):
					hole
				case .passUp:
					nil
				}
			}
			guard holes.count > 1 else { continue }
			GenerationWork.record(holes.count, by: .findingFillsOfGeneratedCases)
			// A call's fill edges follow its property edges, which hold each property once (`TypeFactsDeclaration.edges`).
			let propertyEdgeCount = world.edges(from: declaration).count - holes.count
			var generatedCases = Set<String>()
			for (index, hole) in holes.enumerated() where hole.enumPlace != nil && !world.isReenteredFill(from: declaration, edgeIndex: propertyEdgeCount + index) && !generatedCases.insert(ScopeGenerator.fillCaseKey(of: hole)).inserted {
				placesNothing.insert(EdgePosition(parent: declaration, position: propertyEdgeCount + index))
			}
		}
		var counts = [Int](repeating: 0, count: world.declarationCount)
		var parentsLeft = [Int](repeating: 0, count: world.declarationCount)
		for declaration in 0..<Int32(world.declarationCount) {
			for (position, child) in world.edges(from: declaration).enumerated() where !placesNothing.contains(EdgePosition(parent: declaration, position: position)) && !world.isReenteredFill(from: declaration, edgeIndex: position) {
				parentsLeft[Int(child)] += 1
			}
		}
		counts[Int(world.rootDeclaration)] = 1
		var ready = [world.rootDeclaration]
		while let declaration = ready.popLast() {
			for (position, child) in world.edges(from: declaration).enumerated() where !placesNothing.contains(EdgePosition(parent: declaration, position: position)) && !world.isReenteredFill(from: declaration, edgeIndex: position) {
				let (sum, overflows) = counts[Int(child)].addingReportingOverflow(counts[Int(declaration)])
				counts[Int(child)] = overflows ? Int.max : sum
				parentsLeft[Int(child)] -= 1
				if parentsLeft[Int(child)] == 0 {
					ready.append(child)
				}
			}
		}
		return counts
	}

	/// An edge of `parent`, by its position among the parent's edges.
	private struct EdgePosition: Hashable {
		let parent: DeclarationID
		let position: Int
	}
}
