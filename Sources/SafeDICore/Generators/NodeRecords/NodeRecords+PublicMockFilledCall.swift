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

extension LevelFunctionRecordsObservation {
	/// Whether a fill of one of `places`, those `call` fills, may read a value of the caller’s own: a field of a label the call
	/// hands the called mock from the caller's scope, bound by the called mock's root, whose form the fill reads, where the
	/// records find no nearest declaration of the label in the caller's scope (`FillFacts.callerDeclarations(of:handing:in:)`)
	/// and the copy does not provide every form the fill reads. Such a label's routes meet different declarations, where the
	/// tree's fill keeps its field too, or reach a mock root that binds the label only as the call hands it
	/// (`FillFacts.mockRootBindings(ofLabel:in:)`; a binding of the root is the caller's declaration): where the copy
	/// provides every form read, both keep the field, carried by the case's payload or not. The call's fills are made beside the declarations they find, as the tree's are,
	/// so a fill reads such a declaration where the tree's does, and keeps its field where the tree's does.
	static func readsCallersOwnValue(_ call: DeclarationID, places: [SeamSignature.Hole], in world: TypeFactsGraph) -> Bool {
		let scope = world.scope(of: call)
		guard let publicMockCall = scope.publicMockCall else { return false }
		let callerDeclarations = FillFacts.callerDeclarations(of: call, handing: publicMockCall, in: world)
		let labelsHandedFromCaller = Set(publicMockCall.passedParameters.compactMap { parameter in
			parameter.builder == nil && parameter.dependency.source.isReceived ? parameter.dependency.property.label : nil
		})
		let fillReceivedProperties = scope.fillReceivedProperties
		return places.contains { place in
			let reads = fillReceivedProperties[place.site] ?? []
			return place.fields.contains { field in
				let formsRead = reads.filter { $0.label == field.property.label }
				return labelsHandedFromCaller.contains(field.property.label)
					&& callerDeclarations[field.property.label] == nil
					&& !formsRead.isEmpty
					&& field.isBoundByPublicMockRoot
					&& !formsRead.isSubset(of: CycleParameter.forms(providedBy: field.property))
			}
		}
	}
}

/// The records of a call of another module's public mock that fills places of the mock it calls, made from the world
/// alone: its level functions (`LevelFunctionRecords`), each fill that declares a function or that a member holds the body
/// of, and the call of the root level function each builder it fills is passed (`PublicMockLevelFunctions.rootCallsByLabel`).
/// They join what the call makes of the called mock and its fills alone (`PublicMockCallFillRecords`) to what each fill
/// sees of the caller's scope (`PublicMockCallerFillRecords`).
struct PublicMockFilledCallRecords: Sendable {
	let levelFunctions: LevelFunctionRecords
	/// The call's fills that generate code, one per case, in the order of the call's fill arguments.
	let fills: [FilledCallRecords.Fill]
	/// The keys of the fills a member of a level function holds the body of, which declare no function.
	let inlinedFillKeys: Set<String>
	/// The keys of the fills whose function calls a shared body (`PublicMockCallFillRecords.sharedBodyFillKeys`).
	let sharedBodyFillKeys: Set<String>
	/// The call of its root level function each builder the call fills is passed, by the builder's label.
	let rootCallsByLabel: [String: String]
	/// The fill an override closure of the call is handed a function over for each builder the call fills, by the builder's
	/// label (`PublicMockCallFillRecords.overrideFillsByLabel`).
	let overrideFillsByLabel: [String: PublicMockCallFillRecords.OverrideFill]
	/// The caller's declaration each fill's read of the caller's scope is handed, once per label, in label order: what the
	/// root level functions read where the call is written, so the body builds each before the call.
	let callerReadDeclarations: [Property]
	/// Whether the call is built inside a `@Sendable` function, its own or one around it, where the builder `mock()` takes
	/// for the places of each builder it fills is of the `@Sendable` family, as the walk's (`FilledCall.filledBuilders`).
	let isBuiltInsideSendableFunction: Bool

	/// The records of `call`, reached as `variant`.
	/// - Throws: The refusal of a call whose fills' facts node records leave to the tree, or that a fill encloses.
	/// - Parameter publicMockCalls: What the calls of other modules' public mocks made before found that this call's records
	///   read, its enclosing calls' records among them, to which it adds its own (`PublicMockFilledCallsMemo`).
	/// - Parameter reenteringFill: The fill, of another call, inside which a call re-enters `call`'s root level functions,
	///   whose fields answer the reads of labels it binds (`FillCallerSources.of(facts:call:variant:reenteredFrom:)`), or
	///   `nil` for the call itself.
	static func of(call: DeclarationID, variant: VariantID, in world: TypeFactsGraph, mockRootHoles: SeamHoles?, callerSources: FillCallerSources, publicMockCalls: inout PublicMockFilledCallsMemo, reenteredFrom reenteringFill: VariantID? = nil) throws(NodeRecordRefusal) -> PublicMockFilledCallRecords {
		var readsAboveRoot = false
		var callerReadDeclarationsByLabel = [String: Property]()
		let enclosing = try PublicMockEnclosingCalls.of(call: call, in: world, mockRootHoles: mockRootHoles, memo: &publicMockCalls)
		let callPart = try PublicMockCallFillRecords.of(call: call, in: world, mockRootHoles: mockRootHoles, enclosing: enclosing, fillReferences: &publicMockCalls.fillReferences) { facts in
			// A caller's value a fill reads that the caller builds after the call, or that no declaration above the call
			// answers (`FillCallerSources.readsAnsweredAboveRoot`), is unavailable to the fill: a label its tree receives
			// only if available in every form is passed `nil`, as the walk passes it, as a seam's filled call does
			// (`FilledCallRecords`), and any other is left to the walk. Where a call inside another call's fill re-enters
			// this one, a label that fill binds is read of the fill's field, which answers it.
			let callersDeclarations = callerSources.declarations(facts: facts, call: call, variant: variant)
			let declarations = if let reenteringFill {
				callerSources.declarations(facts: facts, call: call, variant: variant, reenteredFrom: reenteringFill)
			} else {
				callersDeclarations
			}
			let answeredAboveRoot = zip(callerSources.readsAnsweredAboveRoot(facts: facts, call: call, variant: variant), zip(declarations, callersDeclarations)).map { isAnsweredAboveRoot, declared in
				isAnsweredAboveRoot && declared.0 == declared.1
			}
			for (read, isAnsweredAboveRoot) in zip(facts.callerReads, answeredAboveRoot) where isAnsweredAboveRoot {
				let forms = FilledCallRecords.receivedForms(ofLabel: read.label, beneath: facts.declaration, in: world)
				readsAboveRoot = readsAboveRoot || forms.isEmpty || !forms.allSatisfy(\.isOnlyIfAvailable)
			}
			for case let (declared?, false) in zip(declarations, answeredAboveRoot) where callerReadDeclarationsByLabel[declared.label] == nil {
				callerReadDeclarationsByLabel[declared.label] = declared
			}
			let sources = if let reenteringFill {
				callerSources.of(facts: facts, call: call, variant: variant, reenteredFrom: reenteringFill)
			} else {
				callerSources.of(facts: facts, call: call, variant: variant)
			}
			return zip(sources, answeredAboveRoot).map { source, isAnsweredAboveRoot in
				isAnsweredAboveRoot ? .nil : source
			}
		}
		// A value the mock binds at its root, which no declaration of its world holds, read in a form other than only if
		// available, is left to the walk.
		guard !readsAboveRoot else { throw .publicMockCallFills }
		let structsBoundOutside = PublicMockStructsBoundOutsideFills(mockRootHoles: mockRootHoles, routesThroughFills: publicMockCalls.callRoutesThroughFills(of: world, mockRootHoles: mockRootHoles))
		return joining(callPart, PublicMockCallerFillRecords.of(callPart, call: call, variant: variant, sources: callerSources, structsBoundOutside: structsBoundOutside, callerReadDeclarations: callerReadDeclarationsByLabel.sorted { $0.key < $1.key }.map(\.value)), isBuiltInsideSendableFunction: world.family(of: variant) == .sendable)
	}

	/// The records of `call`, reached as `variant`, made of the call part another world made for the module
	/// (`MockWorldsCallParts`), or `nil` where the store holds none for the call's key: its fills re-found in `world` by the
	/// key of the place each fills, and what they see of this world's caller made here. A call inside a fill is not one the
	/// store's part was made for, since the part's world met the call outside any fill.
	static func ofStoredCallPart(call: DeclarationID, variant: VariantID, in world: TypeFactsGraph, callerSources: FillCallerSources) -> PublicMockFilledCallRecords? {
		let scope = world.scope(of: call)
		guard let key = world.publicMockCallParts.key(ofCallOf: scope), case let .success(storedPart)? = world.publicMockCallParts.part(for: key), !FillInnerScopes.isInsideFill(call, in: world), let callPart = storedPart.at(call: call, in: world) else { return nil }
		// A stored part's fills read nothing of the caller's scope (`MockWorldsGraph.callParts`), so it reads no declaration of it.
		// Nor does any fill capture a struct the root binds outside it: a stored part serves only a root that hands its calls no
		// holes of its own (`NodeRecords.publicMockFilledCallRecords`), whose calls pass up no member of a struct of the root's.
		return joining(callPart, PublicMockCallerFillRecords.of(callPart, call: call, variant: variant, sources: callerSources, structsBoundOutside: .none, callerReadDeclarations: []), isBuiltInsideSendableFunction: world.family(of: variant) == .sendable)
	}

	/// The records of a call made of `callPart` and what its fills see of the caller's scope, `callerPart`.
	static func joining(_ callPart: PublicMockCallFillRecords, _ callerPart: PublicMockCallerFillRecords, isBuiltInsideSendableFunction: Bool) -> PublicMockFilledCallRecords {
		PublicMockFilledCallRecords(
			levelFunctions: callPart.levelFunctions,
			fills: callPart.fills.indices.map { index in
				let fill = callPart.fills[index]
				return FilledCallRecords.Fill(facts: fill.facts, signature: fill.signature, functionName: fill.functionName, scopeParameterName: fill.scopeParameterName, callerDeclarations: callerPart.callerDeclarationsOfFills[index], callerDeclarationNamesApart: callerPart.callerDeclarationNamesApartOfFills[index], variant: nil)
			},
			inlinedFillKeys: callPart.inlinedFillKeys,
			sharedBodyFillKeys: callPart.sharedBodyFillKeys,
			rootCallsByLabel: callPart.rootCallsByLabel,
			overrideFillsByLabel: callPart.overrideFillsByLabel,
			callerReadDeclarations: callerPart.callerReadDeclarations,
			isBuiltInsideSendableFunction: isBuiltInsideSendableFunction,
		)
	}
}

/// What each fill of a call of another module's public mock sees of the caller's scope (`PublicMockFilledCallRecords`):
/// the declaration visible where the call declares the fill of each label the fill's tree reads from above it.
struct PublicMockCallerFillRecords: Sendable {
	/// Each fill's declarations, in the order of `PublicMockCallFillRecords.fills` (`FilledCallRecords.Fill.callerDeclarations`).
	let callerDeclarationsOfFills: [[Property]]
	/// The names apart of each fill's declarations, in the same order (`FilledCallRecords.Fill.callerDeclarationNamesApart`).
	let callerDeclarationNamesApartOfFills: [[String: String]]
	/// The caller's declaration each fill's read of the caller's scope is handed (`PublicMockFilledCallRecords.callerReadDeclarations`).
	let callerReadDeclarations: [Property]

	/// What the fills of `callPart`, `call`'s, see of the caller's scope where `call` is reached as `variant`, whose fills'
	/// reads of the caller's scope `callerReadDeclarations` answer. A fill also sees each struct its public mock root binds
	/// outside it that a call beneath it passes a member of up (`structsBoundOutside`).
	static func of(_ callPart: PublicMockCallFillRecords, call: DeclarationID, variant: VariantID, sources: FillCallerSources, structsBoundOutside: PublicMockStructsBoundOutsideFills, callerReadDeclarations: [Property]) -> PublicMockCallerFillRecords {
		PublicMockCallerFillRecords(
			callerDeclarationsOfFills: callPart.fills.map { sources.visibleDeclarations(facts: $0.facts, call: call, variant: variant) + structsBoundOutside.of(fill: $0.facts.declaration) },
			callerDeclarationNamesApartOfFills: callPart.fills.map { sources.rootBindingNamesApart(facts: $0.facts, call: call, variant: variant) },
			callerReadDeclarations: callerReadDeclarations,
		)
	}
}

/// The structs a public mock root binds outside its calls' fills that a call beneath a fill passes a member of up, which
/// the fill's body, laid out alone, declares around it as it does the caller's declarations it reads, as a seam's call's
/// fill declares the seam's (`FilledCallRecords`, `SeamCallRoutes.structsBoundOutside(by:callRoutes:seamHoles:)`): a call
/// built in a `@Sendable` family's level beneath a plain fill reads the level the root binds, which no struct the fill
/// is handed carries.
struct PublicMockStructsBoundOutsideFills: Sendable {
	/// The holes of the public mock root, `nil` for any other root, whose calls pass up no member of a struct of the root's.
	let mockRootHoles: SeamHoles?
	/// The routes of the root's calls whose paths pass through each fill's node (`PublicMockFilledCallsMemo.callRoutesThroughFills(of:mockRootHoles:)`).
	let routesThroughFills: [DeclarationID: [SeamCallRoutes.RouteThroughFill]]

	/// Those of a root whose calls pass up no member of a struct of its own.
	static let none = PublicMockStructsBoundOutsideFills(mockRootHoles: nil, routesThroughFills: [:])

	/// The structs the root binds outside `fill`, a fill's node, that a call beneath it passes a member of up, in the order
	/// of their names.
	func of(fill: DeclarationID) -> [Property] {
		guard let mockRootHoles, let routes = routesThroughFills[fill] else { return [] }
		return SeamCallRoutes.structsBoundOutside(by: routes, callRoutes: mockRootHoles.callRoutes, seamHoles: mockRootHoles)
	}
}

/// What a call of another module's public mock that fills places of the mock it calls makes of the called mock and its
/// fills alone, beside what the root level functions read of the caller's scope (`callerSourcesOf`): its level functions,
/// its fills' functions and names, and the call of the root level function each builder it fills is passed. Every name is
/// the call's own: its fills and dispatchers claim them from one allocator that reserves nothing of the caller's
/// (`FillNames`).
/// What the calls whose fills enclose a call of another module's public mock declare: the fills and dispatchers, by key,
/// and each level function a case of the call re-enters, by its dispatcher's key
/// (`ScopeGeneratorUnderConstruction.enclosingLevelCalls`).
struct PublicMockEnclosingCalls: Sendable {
	let filledCalls: EnclosingFilledCalls
	/// The values each enclosing level function takes of the caller's scope, by its dispatcher's key, where it takes any
	/// (`PublicMockLevelFunctions.levelReentries(amongKeys:)`), as the tree's `enclosingLevelReentriesOfThisCall` holds them.
	let reentryParametersByKey: [String: [Property]]
	/// What the call hands each of those functions it re-enters, by the dispatcher's key: each value read of the call's own
	/// scope (`ScopeGeneratorUnderConstruction.enclosingLevelReentryArguments(ofDispatcherKeyed:)`).
	let reentryArgumentsByKey: [String: [String]]

	/// What a call no fill encloses re-enters: nothing.
	static let none = PublicMockEnclosingCalls(filledCalls: EnclosingFilledCalls(), reentryParametersByKey: [:], reentryArgumentsByKey: [:])

	/// These, beneath a call that declares the fills of `fillNameByKey` and `dispatchers`, whose level functions take
	/// `reentries`: a dispatcher of the call hides an enclosing call's of the same key, and what it takes with it.
	func enclosing(fillNameByKey: [String: String], dispatchers: [ScopeGenerator.FillDispatcher], rootFunctionKeys: Set<String>, reentries: [String: PublicMockLevelFunctions.Reentry]) -> PublicMockEnclosingCalls {
		var parametersByKey = reentryParametersByKey
		for dispatcher in dispatchers {
			parametersByKey[dispatcher.key] = reentries[dispatcher.key]?.parameters
		}
		return PublicMockEnclosingCalls(
			filledCalls: filledCalls.enclosing(fillNameByKey: fillNameByKey, dispatchers: dispatchers, rootFunctionKeys: rootFunctionKeys),
			reentryParametersByKey: parametersByKey,
			reentryArgumentsByKey: [:],
		)
	}

	/// The calls of level functions an enclosing call declares that the cases of `dispatchers`, the call's, lead to, by the
	/// function's dispatcher's key (`ScopeGeneratorUnderConstruction.enclosingLevelCalls`).
	func levelCalls(of dispatchers: [ScopeGenerator.FillDispatcher]) -> [String: PublicMockLevelFunctions.EnclosingLevelCall] {
		var calls = [String: PublicMockLevelFunctions.EnclosingLevelCall]()
		for dispatcher in dispatchers {
			for dispatcherCase in dispatcher.cases {
				if let target = dispatcherCase.target, calls[target.key] == nil, let name = filledCalls.functionNameByKey[target.key] {
					calls[target.key] = .init(name: name, arguments: reentryArgumentsByKey[target.key] ?? [])
				}
			}
		}
		return calls
	}

	/// What the calls enclosing `call` declare: each call of another module's public mock on its first route whose fill
	/// builds the route's next node, outermost first, its records made beneath those around it. What each enclosing call
	/// holds beneath it is made once (`PublicMockFilledCallsMemo`), from what the calls around it hold, so a chain of calls,
	/// each inside a fill of the one before, makes each call's records once rather than once for every call beneath it.
	/// - Parameter memo: What earlier calls of the same world found of the calls enclosing them, to which this adds.
	static func of(call: DeclarationID, in world: TypeFactsGraph, mockRootHoles: SeamHoles?, memo: inout PublicMockFilledCallsMemo) throws(NodeRecordRefusal) -> PublicMockEnclosingCalls {
		guard FillInnerScopes.reentersEnclosingCall(call, in: world) else { return .none }
		let route = world.firstRoute(to: call)
		var enclosing = PublicMockEnclosingCalls.none
		let callerSources = memo.callerSources(of: world)
		for (caller, child) in zip(route, route.dropFirst()) where world.construction(of: caller) == .publicMockCall && world.construction(of: child) == .fill {
			// The route to a caller is the start of the route to `call`, so what encloses the caller is what the calls before
			// it on this route hold beneath them, whichever call's route reaches it first.
			if let beneath = memo.beneathByCall[caller] {
				enclosing = try beneath.get()
			} else {
				let variant = memo.firstVariant(of: caller, in: world)
				let beneath = Result { [enclosing] () throws(NodeRecordRefusal) -> PublicMockEnclosingCalls in
					try PublicMockCallFillRecords.of(call: caller, in: world, mockRootHoles: mockRootHoles, enclosing: enclosing, fillReferences: &memo.fillReferences) { facts in
						callerSources.of(facts: facts, call: caller, variant: variant)
					}.enclosingOfCallsInside
				}
				memo.beneathByCall[caller] = beneath
				enclosing = try beneath.get()
			}
		}
		let variant = memo.firstVariant(of: call, in: world)
		return PublicMockEnclosingCalls(
			filledCalls: enclosing.filledCalls,
			reentryParametersByKey: enclosing.reentryParametersByKey,
			reentryArgumentsByKey: enclosing.reentryParametersByKey.mapValues { parameters in
				parameters.map { "\($0.label): \(callerSources.argument(reading: $0, call: call, variant: variant).spelled)" }
			},
		)
	}
}

struct PublicMockCallFillRecords: Sendable {
	/// One fill of the call: its facts, its function's record, and the names the call gives it.
	struct Fill: Sendable {
		let facts: FillFacts
		let signature: FillSignature
		let functionName: String
		let scopeParameterName: String
		/// The index of the fill's argument among the call's hole arguments, which a call of the same key
		/// (`PublicMockCallKey`, which lists the arguments in order) passes for the same place: `at(call:in:)` finds the
		/// fill's node in another world by it, spelling no fill key.
		let holeIndex: Int32
	}

	/// A fill an override closure is handed a function over, as `ScopeGenerator.PublicMockOverrideBuilder.fill` holds it.
	struct OverrideFill: Sendable {
		let functionName: String
		/// The labels of the values the fill takes, each of which the function hands it what the call passes the called
		/// mock's parameter of that label.
		let parameterLabels: [String]
		/// Whether the fill returns its place's wrapper's builder rather than the value (`FillFacts.takesPayloadFields`).
		let returnsWrapperBuilder: Bool
		/// Whether the fill's place forwards nothing, so that the called `mock()` takes a builder that takes nothing.
		let forwardsNothing: Bool
	}

	let levelFunctions: LevelFunctionRecords
	/// The call's fills that generate code, one per case, in the order of the call's fill arguments.
	let fills: [Fill]
	/// The keys of the fills a member of a level function holds the body of, which declare no function.
	let inlinedFillKeys: Set<String>
	/// The keys of the fills whose text is a function of what they are handed alone, whose function calls a shared body
	/// (`FillEmissionDecisions.rootFunctionFillKeys`, `ScopeGenerator.sharesFillBody(handedParameterFields:)`).
	let sharedBodyFillKeys: Set<String>
	/// The call of its root level function each builder the call fills is passed, by the builder's label.
	let rootCallsByLabel: [String: String]
	/// The fill an override closure of the call is handed a function over for each builder the call fills, by the builder's
	/// label; empty where the call has no such closure: the called mock takes overrides of its own, or the call cannot hand
	/// each builder as a function a person could write (`overrideFillKeys`).
	let overrideFillsByLabel: [String: OverrideFill]
	/// What a call inside one of the call's fills sees of the calls enclosing it: those enclosing this call, beneath this
	/// call's own fills and dispatchers.
	let enclosingOfCallsInside: PublicMockEnclosingCalls

	/// This part where its call is `call` of `world`, a call of the same key (`PublicMockCallKey`) as the one it was made
	/// for in another world: each fill's facts at the node `call` passes for the same place, the part's only declarations
	/// of a world. `nil` where `call` passes no node for a fill's place.
	func at(call: DeclarationID, in world: TypeFactsGraph) -> PublicMockCallFillRecords? {
		// The node the call passes for each fill argument, by its index among the call's hole arguments.
		let edges = world.edges(from: call)
		var fillNodeByHoleIndex = [Int32: DeclarationID]()
		for index in world.fillIndices(ofEdgesIn: edges.indices) {
			let worldFill = world.fill(index)
			fillNodeByHoleIndex[worldFill.holeIndex] = edges[Int(worldFill.edge)]
		}
		var fillsAtCall = [Fill]()
		for fill in fills {
			guard let node = fillNodeByHoleIndex[fill.holeIndex] else { return nil }
			fillsAtCall.append(Fill(facts: fill.facts.at(node), signature: fill.signature, functionName: fill.functionName, scopeParameterName: fill.scopeParameterName, holeIndex: fill.holeIndex))
		}
		return PublicMockCallFillRecords(levelFunctions: levelFunctions, fills: fillsAtCall, inlinedFillKeys: inlinedFillKeys, sharedBodyFillKeys: sharedBodyFillKeys, rootCallsByLabel: rootCallsByLabel, overrideFillsByLabel: overrideFillsByLabel, enclosingOfCallsInside: enclosingOfCallsInside)
	}

	/// The records `call` makes of the called mock and its fills, whose fills' reads of the caller's scope the caller answers
	/// with `callerSourcesOf`, in the order of each fill's `FillFacts.callerReads`: nothing where no fill reads the caller's
	/// scope, so that such a call's part is the same wherever it is made.
	/// - Throws: The refusal of a call whose fills' facts node records leave to the tree, or that a fill encloses.
	/// - Parameter enclosing: What the calls whose fills enclose `call` declare, which its cases re-enter by name.
	/// - Parameter fillReferences: What the walks of the fills of calls made before found for the calls inside them
	///   (`FillReferencesMemo`), which the call reads of its own, and adds what the walk of its own fills finds to.
	static func of(call: DeclarationID, in world: TypeFactsGraph, mockRootHoles: SeamHoles?, enclosing: PublicMockEnclosingCalls, fillReferences: inout FillReferencesMemo, callerSourcesOf: (FillFacts) -> [ArgumentSource]) throws(NodeRecordRefusal) -> PublicMockCallFillRecords {
		GenerationWork.record(1, by: .makingRecordsOfAFilledCall)
		let innerScopes = try FillInnerScopes.ofPublicMockCall(call, in: world, mockRootHoles: mockRootHoles)
		let allFacts = try FillFacts.of(call: call, in: world, levelsOfCallingTree: innerScopes.levelsOfCallingTree).facts()
		guard !LevelFunctionRecordsObservation.readsCallersOwnValue(call, places: allFacts.map(\.hole), in: world) else { throw .fillReadsCallersOwnValue }
		// What the root level functions read of the caller's scope, by label: the form no fill reads optionally first, then
		// in `Property` order, as `ScopeGenerator.publicMockLevelFunctions` chooses it.
		var callerReadFormsByLabel = [String: [Property: (field: SeamSignature.Hole.Field, argument: String)]]()
		var callerArguments = [Property: ArgumentSource]()
		for facts in allFacts {
			let sources = callerSourcesOf(facts)
			for (read, (parameter, source)) in zip(facts.callerReads, zip(facts.parametersTakenOfCallerReads, sources)) {
				callerArguments[parameter] = callerArguments[parameter] ?? source
				if let field = facts.parametersTaken.first(where: { $0.property == parameter }) {
					callerReadFormsByLabel[read.label, default: [:]].merge([parameter: (field, source.spelled)]) { form, _ in form }
				}
			}
		}
		var callerReads = [String: (field: SeamSignature.Hole.Field, argument: String)]()
		for (label, forms) in callerReadFormsByLabel {
			let properties = forms.keys.sorted()
			if let property = properties.first(where: { !$0.typeDescription.isOptional }) ?? properties.first {
				callerReads[label] = forms[property]
			}
		}
		let fillParameters = allFacts.map { (fillKey: $0.key, parameters: $0.memberParameters) }
		let unnamedLevels = FillDispatchers.of(call: call, in: world, fillParameters: fillParameters, innerScopes: innerScopes, enclosing: enclosing.filledCalls)
		let names = FillNames(
			reserving: [String](),
			fills: allFacts.map { FillNames.Fill(caseKey: ScopeGenerator.fillCaseKey(of: $0.hole), functionNameStem: $0.functionNameStem, labelsReadOrDeclared: $0.labelsReadOrDeclared) },
			dispatchers: unnamedLevels.dispatchers.map { FillNames.Dispatcher(key: $0.key, functionNameStem: $0.dispatcher.functionNameStem) },
		)
		let levels = unnamedLevels.named(by: names, enclosing: enclosing.filledCalls) ?? FillDispatchers.of(call: call, in: world, fillParameters: fillParameters, innerScopes: innerScopes, enclosing: enclosing.filledCalls, names: names)
		// A call inside a fill refers to the call's fills and level functions by name, which makes them `@Sendable` or keeps
		// them out of their cases.
		let references = try FillReferences.of(
			call: call,
			fills: allFacts.map { (key: $0.key, node: $0.declaration, payloadLabels: Set($0.hole.enumPlace?.values.map(\.property.label) ?? [])) },
			dispatchers: levels.dispatchers.map(\.dispatcher),
			in: world,
			memo: &fillReferences,
		)
		let decisions = FillEmissionDecisions.of(
			fills: allFacts.map { facts in
				FillEmissionDecisions.Fill(
					key: facts.key,
					hole: facts.hole,
					carrierUse: facts.carrierUse,
					takesPayloadFields: facts.takesPayloadFields,
					labelsReadOrDeclared: Set(facts.labelsReadOrDeclared),
					boundLabels: Set(facts.boundLabels),
					parameters: facts.memberParameters,
					innerScopeParameters: facts.innerScopeParameters,
					declaresFunction: facts.declaresFunction,
					readLabels: facts.labelsReceived,
				)
			},
			dispatchers: levels.dispatchers,
			callerArguments: callerArguments,
			callerMemoArguments: [:],
			references: references,
		)
		var fillParametersByKey = [String: [SeamSignature.Hole.Field]]()
		for facts in allFacts {
			fillParametersByKey[facts.key] = facts.memberParameters
		}
		let levelFunctions = PublicMockLevelFunctions(
			dispatchers: levels.dispatchers.map(\.dispatcher),
			fillParametersByKey: fillParametersByKey,
			roots: levels.builtClosures.map { PublicMockLevelFunctions.Root(label: $0.label, dispatcherKey: $0.rootDispatcherKey, carriedStructs: $0.carriedStructNames) },
			reservedNames: Set(names.fills.map(\.functionName)),
			callerReads: callerReads,
			enclosingLevelCalls: enclosing.levelCalls(of: levels.dispatchers.map(\.dispatcher)),
		)
		// The fills an override closure of the call is handed a function over take each field of their payload by themselves.
		let overrideFillKeys = Self.overrideFillKeys(of: call, facts: allFacts, levels: levels, levelFunctions: levelFunctions, in: world, mockRootHoles: mockRootHoles)
		var memberParameterFieldsByKey = fillParametersByKey
		for facts in allFacts where overrideFillKeys.contains(facts.key) && !facts.takesPayloadFields {
			memberParameterFieldsByKey[facts.key] = facts.payloadFields + facts.parametersTaken
		}
		// A level function holds the body of a fill it hands each value in the form the fill takes it, under its own label,
		// that declares no function (`FillInlining`).
		let calledWithOwnValues = levelFunctions.keysOfFillsCalledWithOwnValues
		var carriesPayloadByTargetKey = [String: Bool]()
		for dispatcher in levels.dispatchers {
			for dispatcherCase in dispatcher.dispatcher.cases {
				if let target = dispatcherCase.target {
					carriesPayloadByTargetKey[target.key] = dispatcherCase.carriesPayload
				}
			}
		}
		var inlinedFillsBindingScope = [String: Bool]()
		for facts in allFacts where decisions.inlinedFillKeys.contains(facts.key) && calledWithOwnValues.contains(facts.key) && !overrideFillKeys.contains(facts.key) && !facts.declaresFunction {
			// The fill binds from its scope each field its tree reads that it is not handed as a parameter of its own.
			inlinedFillsBindingScope[facts.key] = (carriesPayloadByTargetKey[facts.key] ?? false) && !Set(facts.bound).subtracting(facts.parametersTaken.map(\.property.label)).isEmpty
		}
		let records = levelFunctions.records(
			sendableKeys: decisions.sendableKeys,
			inlinedFillsBindingScope: inlinedFillsBindingScope,
			fillsTakingPayloadFields: Set(allFacts.filter(\.takesPayloadFields).map(\.key)).union(overrideFillKeys),
			fillMemberParameterFieldsByKey: memberParameterFieldsByKey,
			typesDeclaredEscaping: Self.typesDeclaredEscaping(beneath: call, in: world),
		)
		// Each fill's argument by its key, which a world built for another root of the call's key finds by index.
		var holeIndexByFillKey = [String: Int32]()
		for case let (index, .fill(hole, _, _)) in world.scope(of: call).holeArguments.enumerated() {
			holeIndexByFillKey[ScopeGenerator.fillKey(of: hole)] = Int32(index)
		}
		// Each fill one case's place makes, named as the call names it.
		var fills = [Fill]()
		var seenCaseKeys = Set<String>()
		for facts in allFacts where seenCaseKeys.insert(ScopeGenerator.fillCaseKey(of: facts.hole)).inserted {
			let caseKey = ScopeGenerator.fillCaseKey(of: facts.hole)
			if let functionName = names.functionName(ofFill: caseKey), let scopeParameterName = names.scopeParameterName(ofFill: caseKey), let holeIndex = holeIndexByFillKey[facts.key] {
				fills.append(Fill(
					facts: facts,
					signature: FilledCallRecords.signature(of: facts, isSendable: decisions.sendableKeys.contains(facts.key), isCalledByOverrideClosure: overrideFillKeys.contains(facts.key)),
					functionName: functionName,
					scopeParameterName: scopeParameterName,
					holeIndex: holeIndex,
				))
			}
		}
		// The dispatchers name each root by the label the called mock's generated-only function takes the builder under; the call
		// passes it by the builder's label.
		let builders = world.scope(of: call).publicMockCall?.builders ?? []
		func label(ofBuilderTakenAs generatedOnlyLabel: String) -> String {
			builders.first { $0.generatedOnlyArgumentLabel == generatedOnlyLabel }?.label ?? generatedOnlyLabel
		}
		var rootCallsByLabel = [String: String]()
		for (generatedOnlyLabel, rootCall) in levelFunctions.rootCallsByLabel(passingNilFor: []) {
			rootCallsByLabel[label(ofBuilderTakenAs: generatedOnlyLabel)] = rootCall
		}
		// A builder whose root dispatcher an enclosing call declares, as a fill that builds the called type again calls it,
		// is passed the enclosing call's root level function, handed first the struct of each of the caller's levels the function
		// takes (`FillDispatchers.Closure.carriedStructBindings`), as a root level function is (`rootCall(of:for:passingNilFor:)`),
		// then what the call reads of its own scope, as the walk passes it.
		for closure in levels.builtClosures where levelFunctions.rootMembers(ofDispatcherKeyed: closure.rootDispatcherKey) == nil {
			guard let name = enclosing.filledCalls.functionNameByKey[closure.rootDispatcherKey] else { continue }
			let arguments = zip(closure.carriedStructs, closure.carriedStructBindings).map { "\($0.upName.spelledAsArgumentLabel): \($1)" } + (enclosing.reentryArgumentsByKey[closure.rootDispatcherKey] ?? [])
			rootCallsByLabel[label(ofBuilderTakenAs: closure.label)] = "\(name)(\(arguments.joined(separator: ", ")))"
		}
		var overrideFillsByLabel = [String: OverrideFill]()
		for closure in levels.builtClosures where !overrideFillKeys.isEmpty {
			if let target = levelFunctions.rootMembers(ofDispatcherKeyed: closure.rootDispatcherKey)?.first?.fillTakingOnlyItsPayload, let facts = allFacts.first(where: { $0.key == target.key }) {
				overrideFillsByLabel[label(ofBuilderTakenAs: closure.label)] = OverrideFill(
					functionName: target.name,
					parameterLabels: (memberParameterFieldsByKey[target.key] ?? []).map(\.property.label),
					returnsWrapperBuilder: facts.takesPayloadFields,
					forwardsNothing: facts.hole.forwardedType == nil,
				)
			}
		}
		// A fill whose function the call keeps, whose tree reads nothing but what its case and parameters hand it, calls a
		// shared body.
		// A fill whose tree calls the call's own fills or level functions by name (`FillReferences`) sees them only where the
		// call declares them, so its body is shared with no other call.
		let sharedBodyFillKeys = Set(allFacts.filter { facts in
			inlinedFillsBindingScope[facts.key] == nil
				&& references.referencesByFillKey[facts.key, default: []].isEmpty
				&& facts.innerScopeParameters.isEmpty
				&& facts.labelsReceived.isSubset(of: Set(facts.boundLabels).union(facts.memberParameters.map(\.property.label)))
		}.map(\.key))
		return PublicMockCallFillRecords(
			levelFunctions: records,
			fills: fills,
			inlinedFillKeys: Set(inlinedFillsBindingScope.keys),
			sharedBodyFillKeys: sharedBodyFillKeys,
			rootCallsByLabel: rootCallsByLabel,
			overrideFillsByLabel: overrideFillsByLabel,
			enclosingOfCallsInside: enclosing.enclosing(
				fillNameByKey: Dictionary(allFacts.compactMap { facts in names.functionName(ofFill: ScopeGenerator.fillCaseKey(of: facts.hole)).map { (facts.key, $0) } }, uniquingKeysWith: { first, _ in first }),
				dispatchers: levels.dispatchers.map(\.dispatcher),
				rootFunctionKeys: decisions.rootFunctionFillKeys.union(decisions.rootFunctionDispatcherKeys),
				reentries: levelFunctions.levelReentries(amongKeys: Set(levels.dispatchers.map(\.key))),
			),
		)
	}

	/// The fills an override closure of `call` is handed a function over, as `ScopeGenerator.publicMockOverrideBuilders`
	/// decides them: none where the called mock takes overrides, or where some builder the call fills is not filled by one
	/// fill that takes only its payload, of a place that forwards nothing or returns its wrapper's builder, whose payload's
	/// fields the called mock's hand-written mock takes by label and type. Nor where the call passes up a builder it does not
	/// fill to a mock root built with its builders (`mockRootHoles`), a public mock, whose body holds only the struct its
	/// caller built, from which no builder a person writes can be made: the call hands that builder's override nothing.
	fileprivate static func overrideFillKeys(of call: DeclarationID, facts allFacts: [FillFacts], levels: FillDispatchers, levelFunctions: PublicMockLevelFunctions, in world: TypeFactsGraph, mockRootHoles: SeamHoles?) -> Set<String> {
		let scope = world.scope(of: call)
		guard let publicMockCall = scope.publicMockCall, !publicMockCall.takesOverrides,
		      mockRootHoles == nil || levels.builtClosures.count == scope.calledBuilders?.builders.count
		else { return [] }
		let builderLabels = Set(levels.builtClosures.map(\.label))
		var parameterTypesByLabel = [String: TypeDescription]()
		for argument in scope.instantiable.mockInitializer?.arguments ?? [] where !builderLabels.contains(argument.innerLabel) && parameterTypesByLabel[argument.innerLabel] == nil {
			parameterTypesByLabel[argument.innerLabel] = argument.typeDescription
		}
		var keys = Set<String>()
		for closure in levels.builtClosures {
			let members = levelFunctions.rootMembers(ofDispatcherKeyed: closure.rootDispatcherKey) ?? []
			let fillTargets = members.compactMap(\.fillTakingOnlyItsPayload)
			guard fillTargets.count == members.count, Set(fillTargets.map(\.key)).count == 1, let target = fillTargets.first,
			      let facts = allFacts.first(where: { $0.key == target.key }),
			      facts.hole.forwardedType == nil || facts.takesPayloadFields,
			      (facts.payloadFields + facts.parametersTaken).allSatisfy({ parameterTypesByLabel[$0.property.label] == $0.property.typeDescription })
			else { return [] }
			keys.insert(target.key)
		}
		return keys
	}

	/// The types the tree beneath `declaration` declares `@escaping`, as the tree's generator of the node unions them.
	fileprivate static func typesDeclaredEscaping(beneath declaration: DeclarationID, in world: TypeFactsGraph) -> Set<TypeDescription> {
		var escaping = Set<TypeDescription>()
		var pending = [declaration]
		var visited: Set = [declaration]
		while let next = pending.popLast() {
			let scope = world.scope(of: next)
			escaping.formUnion(scope.instantiable.typesDeclaredEscapingByItsDeclaration)
			escaping.formUnion(scope.publicMockCall?.typesDeclaredEscaping ?? [])
			escaping.formUnion(scope.seamCall?.typesDeclaredEscaping ?? [])
			for child in world.edges(from: next) where visited.insert(child).inserted {
				pending.append(child)
			}
		}
		return escaping
	}
}

/// What the records of one world's calls of other modules' public mocks share: what each call that encloses others holds
/// beneath it (`PublicMockEnclosingCalls.of(call:in:mockRootHoles:memo:)`), made once per call, the world's first
/// variant of each declaration and its fills' caller sources, each found once, and what the walks of their fills found
/// (`FillReferencesMemo`). One memo serves the calls of one world made with the same holes of the mock root.
struct PublicMockFilledCallsMemo: Sendable {
	init() {}

	/// What each enclosing call holds beneath it, by the call, or why its records refuse it.
	var beneathByCall = [DeclarationID: Result<PublicMockEnclosingCalls, NodeRecordRefusal>]()
	/// What the walks of the calls' fills found for the calls inside them.
	var fillReferences = FillReferencesMemo()

	/// The first variant of `declaration` in variant order, the root's for a declaration no variant is of.
	mutating func firstVariant(of declaration: DeclarationID, in world: TypeFactsGraph) -> VariantID {
		let firstVariants: [VariantID?]
		if let found = firstVariantByDeclaration {
			firstVariants = found
		} else {
			var found = [VariantID?](repeating: nil, count: world.declarationCount)
			for variant in (0..<VariantID(world.variantCount)).reversed() {
				found[Int(world.declaration(of: variant))] = variant
			}
			firstVariantByDeclaration = found
			firstVariants = found
		}
		return firstVariants[Int(declaration)] ?? world.rootVariant
	}

	/// The routes of the calls of `world`'s root, a public mock whose holes are `mockRootHoles`, whose paths pass through
	/// each fill's node (`SeamCallRoutes.callRoutesThroughFills(in:callRoutes:)`), made the first time they are asked for:
	/// one walk per route for the world, rather than one per call. Empty for a root that is no public mock with holes.
	mutating func callRoutesThroughFills(of world: TypeFactsGraph, mockRootHoles: SeamHoles?) -> [DeclarationID: [SeamCallRoutes.RouteThroughFill]] {
		if let found = callRoutesThroughFillsOfWorld {
			return found
		} else {
			let made = mockRootHoles.map { SeamCallRoutes.callRoutesThroughFills(in: world, callRoutes: $0.callRoutes) } ?? [:]
			callRoutesThroughFillsOfWorld = made
			return made
		}
	}

	/// The sources of `world`'s fills' caller reads, made the first time they are asked for.
	mutating func callerSources(of world: TypeFactsGraph) -> FillCallerSources {
		if let found = callerSourcesOfWorld {
			return found
		} else {
			let made = FillCallerSources(world: world)
			callerSourcesOfWorld = made
			return made
		}
	}

	private var firstVariantByDeclaration: [VariantID?]?
	private var callerSourcesOfWorld: FillCallerSources?
	private var callRoutesThroughFillsOfWorld: [DeclarationID: [SeamCallRoutes.RouteThroughFill]]?
}
