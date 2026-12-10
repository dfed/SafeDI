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
	/// Whether a call of another module's public mock of the same called type as `declaration`'s, which no other such call
	/// encloses, is among its ancestors: a call that declares its root level function itself.
	private static func isEnclosedByOutermostCall(ofTypeOf declaration: DeclarationID, in world: some NodeRecordSources & NodeRecordCallSources & NodeRecordVariantCount & NodeRecordFillFacts) -> Bool {
		let calledType = world.scope(of: declaration).instantiable.concreteInstantiable
		return ancestors(of: declaration, in: world).contains { ancestor in
			world.construction(of: ancestor) == .publicMockCall
				&& world.scope(of: ancestor).instantiable.concreteInstantiable == calledType
				&& !ancestors(of: ancestor, in: world).contains { world.construction(of: $0) == .publicMockCall }
		}
	}

	/// The records of each call of another module's public mock whose functions a call inside a fill of `declaration`, itself
	/// such a call, re-enters, where that enclosing call neither is `declaration` nor encloses it: a fill two calls of
	/// different types share, whose tree builds a call of one of them again, re-enters on its first route the functions of
	/// the call of that type (`PublicMockEnclosingCalls.of(call:in:mockRootHoles:memo:)`), which the other call's function
	/// then declares too, so that the call its fill builds finds them. 2.4.5 writes such a call declaring the functions of its
	/// own fills under the other call's fill, which build the same values. Only an enclosing call whose fills read nothing of
	/// its caller's scope is declared again, since the other call's scope need not hold what they read.
	/// - Throws: `NodeRecordRefusal.publicMockCallFills` where such a call's fills read its caller's scope.
	static func callsReenteredBeneath(_ declaration: DeclarationID, in world: some NodeRecordWholeWorldFacts & NodeRecordSources & NodeRecordVariantCount, filledCalls: inout FilledCallRecordsMemo) throws(NodeRecordRefusal) -> [PublicMockFilledCallRecords] {
		// A call on a cycle is one whose fill builds it again, which re-enters its own functions.
		guard !world.isOnCycle(declaration) else { return [] }
		let calledType = world.scope(of: declaration).instantiable.concreteInstantiable
		let ancestorsOfCall = ancestors(of: declaration, in: world)
		var enclosingCalls = [DeclarationID]()
		for fill in world.edges(from: declaration) where world.construction(of: fill) == .fill {
			// An inner call whose fills are re-entered on every route is on no cycle once they are left out, and re-enters the
			// levels of the call of its type that encloses it on its first route all the same
			// (`TypeFactsWalk.keysTakenBeneathFills(of:in:)`).
			for inner in world.edges(from: fill) where world.construction(of: inner) == .publicMockCall && (world.isOnCycle(inner) || (0..<world.edges(from: inner).count).contains { world.isReenteredFill(from: inner, edgeIndex: $0) }) {
				let isOnCycle = world.isOnCycle(inner)
				let innerType = world.scope(of: inner).instantiable.concreteInstantiable
				guard innerType != calledType else { continue }
				// The call of the inner call's type whose fills it re-enters on its first route, or the inner call itself where no
				// such call encloses it there: it then declares its level functions, but the fill they call closes its cycle, so
				// its place declares no function for it.
				let route = world.firstRoute(to: inner)
				let enclosingOfItsType = zip(route, route.dropFirst()).filter { caller, child in
					world.construction(of: caller) == .publicMockCall && world.construction(of: child) == .fill && world.scope(of: caller).instantiable.concreteInstantiable == innerType
				}.map(\.0)
				for caller in enclosingOfItsType.isEmpty ? (isOnCycle ? [inner] : []) : enclosingOfItsType where caller != declaration && !ancestorsOfCall.contains(caller) && !enclosingCalls.contains(caller) {
					enclosingCalls.append(caller)
				}
			}
		}
		var reentered = [PublicMockFilledCallRecords]()
		for caller in enclosingCalls {
			guard let variant = filledCalls.variants(of: caller, in: world).first, case let .success(records) = filledCalls.publicMockRecords(of: caller, variant: variant, in: world), records.callerReadDeclarations.isEmpty else { throw .publicMockCallFills }
			reentered.append(records)
		}
		return reentered
	}

	/// The declarations above `declaration` on any route from the root, each once.
	private static func ancestors(of declaration: DeclarationID, in world: some NodeRecordSources & NodeRecordCallSources & NodeRecordVariantCount & NodeRecordFillFacts) -> Set<DeclarationID> {
		var visited = Set<DeclarationID>()
		var stack = world.parents(of: declaration).map(\.parent)
		while let ancestor = stack.popLast() {
			guard visited.insert(ancestor).inserted else { continue }
			stack.append(contentsOf: world.parents(of: ancestor).map(\.parent))
		}
		return visited
	}

	/// The record of `declaration`'s place where its call of another module's public mock fills a builder of the mock it calls
	/// (`PublicMockFilledCallRecords`): a call the engine spells where its place is written (`InPlaceCall`), as the walk writes
	/// it (`MockLowering.Walk.publicMockCallNode`): its function makes again each member of a loop of builders the call is a
	/// member of (`loopRebindings`), then holds each fill that declares a function, then the call's
	/// level functions, each member that holds a fill's body holding it, then the mock's guard line, then the rebindings of
	/// what it receives named apart, and returns the call, which hands each builder it fills the call of its root level
	/// function, or the builder `mock()` takes for the places its fills build, where it is set
	/// (`MockRootNames.filledCallBuilders`). A fill's body is its place laid out by the engine with what the fill binds and
	/// takes declared around it, as a seam call's fill is (`filledSeamCallRecord`).
	/// - Parameters:
	///   - records: The records of the call's fills, which its claim read too (`FilledCallRecordsMemo`).
	///   - fillsSharingTheirType: The keys of the call's fills whose type another fill of the world builds. Such a fill whose
	///     text is a function of what it is handed alone calls a shared body (`FilledCallRecords.Fill.sharedBodyFunctionCode`),
	///     which the root declares once where two or more fills call it, as the walk does
	///     (`MockLowering.Walk.declareFillBodies`); every other fill is written whole, as the walk writes a body one fill calls.
	///   - childPlaces: The declaration and place of each of the node's children, in the order its body builds them.
	///   - typesDeclaredEscapingOf: The types a node's tree declares `@escaping`.
	///   - cycleVariantsMadeBefore: The variants of the per-type plan of the world's cycles made before the call, in the
	///     plan's order, which a loop of builders inside a fill calls by index, as `filledSeamCallRecord`'s.
	/// - Throws: `NodeRecordRefusal.publicMockCallFills` where the records do not make the call, and
	///   `NodeRecordRefusal.notLaidOut` where the engine cannot lay a fill's body out.
	static func publicMockFilledCallRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordSources & NodeRecordCallSources & NodeRecordVariantCount & NodeRecordFillFacts,
		records: Result<PublicMockFilledCallRecords, NodeRecordRefusal>,
		fillsSharingTheirType: Set<String>,
		receivesBoundAgain: [MockReceiveBoundAgain],
		wrapperArgumentNames: [Property: String],
		loopRebindings: [GeneratedCode],
		enteredSlots: MockEnteredSlots?,
		typesDeclaredEscaping: Set<TypeDescription>,
		childPlaces: [(declaration: DeclarationID, variant: VariantID, place: GeneratedCode)],
		typesDeclaredEscapingOf: (DeclarationID) -> Set<TypeDescription>,
		variantIsBuiltInSendableFunction: Bool,
		ownStructRoute: PublicMockCallRoute?,
		cycleVariantsMadeBefore: (() throws(NodeRecordRefusal) -> [CycleVariantRecord])? = nil,
		enclosingCallsReenteredByFills: [String: AliasPlaceRecord] = [:],
		makesReenteredCallOnly: Bool = false,
		reenteredOutsideTheirCalls: [PublicMockFilledCallRecords] = [],
		functionsClosedOnOutsideOf: (VariantID) -> Set<String>,
	) throws(NodeRecordRefusal) -> AliasPlaceRecord {
		let scope = world.scope(of: declaration)
		guard let call = scope.publicMockCall, case let .success(records) = records else { throw NodeRecordRefusal.publicMockCallFills }
		// A call inside a fill's tree, which the fill's tree builds again, reads no override and names no guard of its own. One
		// that declares neither a level function nor a fill of its own hands each builder a level function of the enclosing
		// call it re-enters. Beneath the root of that call, it tries no builder `mock()` takes before it, as 2.4.6 writes such
		// a call; re-entering the root level of an outermost call of its type, it tries it, as that call does.
		// In a world holding copies beneath a fill, a call reached through no fill too, whose mock takes its overrides as an
		// argument, reads them, as 2.4.5 writes it: built again inside the fills, it passes none (the argument of a body that
		// holds no configuration is left out). A call whose override is a builder its caller's configuration holds reads none
		// anywhere, as on the line: inside the fills, that builder is not in reach.
		let isInsideFillTree = FillInnerScopes.isInsideFill(declaration, in: world)
			&& (world.wholeWorld?.holdsFillCopies != true || !call.takesOverrides || !FillInnerScopes.isReachedThroughNoFill(declaration, in: world))
		let fillVariants = world.wholeWorld.map { Self.fillVariantsByCaseKey(of: declaration, variant: variant, in: $0) } ?? [:]
		let handsEnclosingFunctionsOnly = isInsideFillTree
			&& records.levelFunctions.functionNames.isEmpty
			&& !records.fills.contains { fill in childPlaces.contains { $0.declaration == fill.facts.declaration } }
			&& !isEnclosedByOutermostCall(ofTypeOf: declaration, in: world)
		// The builder `mock()` takes for the places of each builder the call fills, where it takes one, which a test passes in
		// place of the fills: of the `@Sendable` family for a call built inside a `@Sendable` function, as the walk's
		// (`FilledCall.filledBuilders`).
		// A call inside a fill that a `@Sendable` function of its own encloses (a fill of a place built in a `@Sendable`
		// function) is of the `@Sendable` family though neither its world's variant nor its records say so: `mock()` takes a
		// builder for every family its calls fill, so where it takes none of the plain family of a hole type this call fills
		// and one of the `@Sendable` family, the call is of the `@Sendable` one, whose builder it reads, as the walk's does.
		var builders = [String: MockFilledCallBuilder]()
		for label in records.rootCallsByLabel.keys where !handsEnclosingFunctionsOnly {
			let family = call.builders.first { $0.label == label }.map { MockFilledCallBuilder.Family(holeType: $0.enumKey.holeType, isSendable: $0.enumKey.isSendable || records.isBuiltInsideSendableFunction || variantIsBuiltInSendableFunction) }
			let sendableFamily = family.flatMap { isInsideFillTree && !$0.isSendable ? MockFilledCallBuilder.Family(holeType: $0.holeType, isSendable: true) : nil }
			builders[label] = family.flatMap { world.rootLevelNames.filledCallBuilder(of: $0) } ?? sendableFamily.flatMap { world.rootLevelNames.filledCallBuilder(of: $0) }
		}
		// A public mock takes a builder for the places of each family its calls fill, which the call tries before its fills
		// (`PublicMockPlan.filledCallBuildersByFamily`), whether its plan is read from its tree or from its world
		// (`ScopeGenerator.publicMockFilledFamilies(ofWorldNames:)`). Where its names hold none, the walk writes the call,
		// rather than the records writing it without the builder `mock()` takes.
		guard world.mockRootNames.publicMock == nil || handsEnclosingFunctionsOnly || records.rootCallsByLabel.keys.allSatisfy({ builders[$0] != nil }) else { throw NodeRecordRefusal.publicMockCallFills }
		let inputs = try publicMockCallInputs(
			of: declaration,
			variant: variant,
			in: world,
			receivesBoundAgain: receivesBoundAgain,
			wrapperArgumentNames: wrapperArgumentNames,
			loopRebindings: [],
			enteredSlots: enteredSlots,
			typesDeclaredEscaping: typesDeclaredEscaping,
			filledLabels: Set(records.rootCallsByLabel.keys),
			takesOverrideFills: records.rootCallsByLabel.keys.contains { builders[$0] != nil && records.overrideFillsByLabel[$0] != nil },
			isSpelledInPlace: true,
			isInsideFillTree: isInsideFillTree && !FillInnerScopes.isReachedThroughNoFill(declaration, in: world),
			ownStructRoute: ownStructRoute,
		)
		// The names a fill's body sees where the call declares it, which a function laid out inside it is named apart from:
		// the call's function, its level functions and its fills.
		var functionNames = [ScopeGenerator.functionName(toBuildPropertyNamed: inputs.property.label)]
		functionNames.append(contentsOf: records.levelFunctions.functionNames)
		functionNames.append(contentsOf: records.fills.map(\.functionName))
		// The functions of the calls a call inside the fills re-enters, which this call's function declares too
		// (`callsReenteredBeneath(_:in:filledCalls:)`).
		for reenteredCall in reenteredOutsideTheirCalls {
			functionNames.append(contentsOf: reenteredCall.levelFunctions.functionNames)
			functionNames.append(contentsOf: reenteredCall.fills.map(\.functionName))
		}
		// The fills that call a body they may share with another fill of the world: their text depends on the world, so such a
		// call is spelled by each root and read from no store.
		let sharedBodyFillKeys = records.sharedBodyFillKeys.intersection(fillsSharingTheirType)
		// A loop of builders inside a fill is laid out from the per-type plan of the world's cycles, whose variants under the
		// call are made before it (`NodeRecords.cycleVariants`): the fill's closing places call them by index.
		let variants = try cycleVariantsMadeBefore?() ?? []
		// The key of a call whose part the module's roots share, whose fills' functions one root spells for every root. A call
		// that makes members of its loop again holds statements of its own root's, and a call whose fills can close cycles on
		// the variants of its world's plan reads that world's records, so each is spelled by its root alone.
		// A fill whose tree closes a cycle on a function its root declares names that function (`functionsClosedOnOutsideOf`),
		// so its call is spelled by its root alone too.
		let closesOnRootFunctions = childPlaces.contains { !functionsClosedOnOutsideOf($0.variant).isEmpty }
		let sharedCall = sharedBodyFillKeys.isEmpty && loopRebindings.isEmpty && variants.isEmpty && reenteredOutsideTheirCalls.isEmpty && !closesOnRootFunctions ? world.publicMockCallParts.key(ofCallOf: scope).flatMap { world.publicMockCallParts.isShared($0) ? $0 : nil } : nil
		// The record of the call's place, read whole where the first root of the call's key made it with equal inputs: this
		// root then makes no record of the call, and builds neither the set of names nor the keys of the call's statements.
		let placeKey = sharedCall.flatMap { sharedCall in
			inputs.key.map { callKey in
				FilledCallPlaceKey(
					sharedCall: sharedCall,
					functionNames: functionNames,
					call: callKey,
					filledBuilders: records.rootCallsByLabel.reduce(into: [:]) { filledBuilders, entry in
						let builder = builders[entry.key]
						let overrideFill = builder == nil ? nil : records.overrideFillsByLabel[entry.key]
						filledBuilders[entry.key] = FilledCallPlaceKey.FilledBuilder(
							rootCall: entry.value,
							builderName: builder?.name,
							builderIsOptional: builder?.isOptional,
							overrideFillFunctionName: overrideFill?.functionName,
							overrideFillParameterLabels: overrideFill?.parameterLabels,
							overrideFillReturnsWrapperBuilder: overrideFill?.returnsWrapperBuilder,
							overrideFillForwardsNothing: overrideFill?.forwardsNothing,
						)
					},
					callerReads: records.callerReadDeclarations.map { "\($0.label): \($0.typeDescription.asSource)" },
				)
			}
		}
		let namesInScope: Set<String>
		let spelledCall: SpelledCallKey?
		if !makesReenteredCallOnly, let placeKey, let stored = world.publicMockCallParts.placeRecord(of: placeKey) {
			if let observer = ClosedCallStatementsObservation.observer {
				let namesInScope = Set(functionNames)
				let spelledCall = SpelledCallKey(call: placeKey.sharedCall, namesInScope: namesInScope)
				try observer.function(ClosedCallStatementsObservation.Reading(stored: stored.call?.statementsBeforeLeadingStatement ?? [], spelledByReader: statementsBeforeGuard(of: records, sharedBodyFillKeys: sharedBodyFillKeys, spelledCall: spelledCall, namesInScope: namesInScope, childPlaces: childPlaces, fillVariantsByCaseKey: fillVariants, typesDeclaredEscapingOf: typesDeclaredEscapingOf, variants: variants, functionsClosedOnOutsideOf: functionsClosedOnOutsideOf, in: world)))
			}
			return stored.withPlanNodeOfItsOwn
		} else {
			namesInScope = Set(functionNames)
			spelledCall = sharedCall.map { SpelledCallKey(call: $0, namesInScope: namesInScope) }
		}
		// The statements the store holds for the call.
		let closedCall = spelledCall.map { ClosedCallKey(spelledCall: $0, callRecord: scope.identity) }
		GenerationWork.record(1, by: .makingFilledCallPlaceRecord)
		// What the call hands each builder it fills: the struct its root level function returns, unless `mock()` takes a
		// builder for the places of the builder's family, which a test passes in place of the fills.
		var filledBuilderValues = [String: String]()
		// What the call's override closure is handed for each builder it fills, where it has one.
		var overrideFills = [String: MockOverrideFill]()
		for (label, rootCall) in records.rootCallsByLabel {
			let builder = builders[label]
			filledBuilderValues[label] = builder?.structValue(fillsStruct: rootCall) ?? rootCall
			if let builder, let fill = records.overrideFillsByLabel[label] {
				overrideFills[label] = MockOverrideFill(fill: fill, builder: builder)
			}
		}
		var record = publicMockCallRecord(from: inputs, filledBuilderValues: filledBuilderValues, overrideFills: overrideFills)
		let calledType = record.concreteType
		// A receive the call binds again under its label is read from that binding, which its function declares after the
		// mock's guard, where no declaration of the body the call is placed in answers it; the function captures the name
		// apart the binding reads in its place.
		// A builder the call passes up whose place's receive is bound again is handed the builder's struct made of that
		// binding, as the walk hands it (`MockLowering.Walk.publicMockCallNode`).
		var callerReads = [PlaceRead]()
		for (position, read) in record.arguments.enumerated() {
			guard let receive = receivesBoundAgain.first(where: { $0.property.label == read.label }) else {
				callerReads.append(read)
				continue
			}
			guard let spelled = TypeKeyLayout.spelledRead(read, declaredAs: receive.property.typeDescription.strippingEscaping) else { throw NodeRecordRefusal.publicMockCallFills }
			var argumentValues = record.argumentValues
			// The binding answers the receive whatever value the call held for it: a builder the call passes up is handed its
			// struct made of the binding, every other argument the binding itself.
			if case let .implicitMemberCall(name, arguments: _)? = argumentValues[position] {
				argumentValues[position] = .spliced([.text(".\(name)(\(ReservedName.noScopeArgumentLabel): \(spelled))")])
			} else {
				argumentValues[position] = .spliced([.text(spelled)])
			}
			record.argumentValues = argumentValues
			if let nameApart = receive.nameApart {
				callerReads.append(PlaceRead(argumentLabel: nameApart.label, label: nameApart.label, property: nameApart, source: .binding(label: nameApart.label)))
			}
		}
		// What the call reads of the caller's scope, which its function captures: its arguments but a builder's value, and
		// what its fills read of it, which a fill reads where routes to its case nested by type hold different labels
		// (`ScopeGeneratorUnderConstruction.callerReads(of:child:)`): the case then has
		// a place on each route, each a fill of one type, written whole, as the walk writes each.
		var reads = callerReads.filter { argument in
			guard case .spelledArgument = argument.source else { return true }
			return false
		}
		for declaration in records.callerReadDeclarations where !reads.contains(where: { $0.label == declaration.label }) {
			reads.append(PlaceRead(argumentLabel: declaration.label, label: declaration.label, property: declaration, source: .binding(label: declaration.label)))
		}
		// A fill whose tree builds this call again declares it in its place, naming the call's level functions rather than
		// declaring its fills again, and naming no guard, as 2.4.5 writes it (`TypeKeyLayout.reenteredCalls`).
		// It reads no override either: no configuration holds a field for a place a fill builds, so a call whose one
		// declaration the root's own tree builds too with its override reads none where a fill builds it again.
		var reenteredRecord = record.callingPublicMockWithNoOverride
		reenteredRecord.callFields = CallFields(leadingStatement: nil, closureArguments: [])
		// The call built again reads no override, as a call inside a fill's tree reads none (`fillsAPlace`), where the call
		// itself, reached outside the fills too, reads its own.
		if world.wholeWorld?.holdsFillCopies == true, let last = reenteredRecord.arguments.last, last.argumentLabel == ReservedName.mockOverridesParameterName {
			reenteredRecord.argumentValues[reenteredRecord.arguments.count - 1] = nil
			reenteredRecord.arguments.removeLast()
		}
		var reentered = AliasPlaceRecord(property: record.property, fulfillingProperty: nil, text: "", reads: reads)
		reentered.declaredFunctionNames = [record.functionName]
		reentered.call = InPlaceCall(record: reenteredRecord, statementsBeforeLeadingStatement: [], statementsAfterLeadingStatement: receivesBoundAgain.map(\.place))
		// An enclosing call of another module's public mock that a fill's tree closes a cycle on is declared in the fill's place
		// as well, as the call itself is, by its function's name.
		guard !makesReenteredCallOnly else { return reentered }
		var reenteredCalls = enclosingCallsReenteredByFills
		reenteredCalls[record.functionName] = reentered
		// The statements the call declares before its guard, read whole where the first root of the call's key stored them:
		// this root then lays out no fill and spells no level function.
		let statements: [GeneratedCode]
		if let closedCall, let stored = world.publicMockCallParts.closedStatements(of: closedCall) {
			if let observer = ClosedCallStatementsObservation.observer {
				try observer.function(ClosedCallStatementsObservation.Reading(stored: stored, spelledByReader: statementsBeforeGuard(of: records, sharedBodyFillKeys: sharedBodyFillKeys, spelledCall: spelledCall, namesInScope: namesInScope, childPlaces: childPlaces, fillVariantsByCaseKey: fillVariants, typesDeclaredEscapingOf: typesDeclaredEscapingOf, reenteredCalls: reenteredCalls, variants: variants, functionsClosedOnOutsideOf: functionsClosedOnOutsideOf, in: world)))
			}
			statements = stored
		} else {
			statements = try statementsBeforeGuard(of: records, sharedBodyFillKeys: sharedBodyFillKeys, spelledCall: spelledCall, namesInScope: namesInScope, childPlaces: childPlaces, fillVariantsByCaseKey: fillVariants, typesDeclaredEscapingOf: typesDeclaredEscapingOf, reenteredCalls: reenteredCalls, variants: variants, functionsClosedOnOutsideOf: functionsClosedOnOutsideOf, in: world)
			if let closedCall {
				SpelledFillRecording.continuation?.yield(.closedCall(closedCall, statements: statements))
			}
		}
		// The fills and level functions of the calls a call inside this call's fills re-enters, which no call around this one
		// declares (`callsReenteredBeneath(_:in:filledCalls:)`).
		var reenteredStatements = [GeneratedCode]()
		for reenteredCall in reenteredOutsideTheirCalls {
			guard reenteredCall.fills.allSatisfy({ fill in childPlaces.contains { $0.declaration == fill.facts.declaration } }) else { throw NodeRecordRefusal.publicMockCallFills }
			// The re-entered call's fills are cases of that call, which this call's edges do not name: each is laid out at the
			// first place of its node.
			reenteredStatements += try statementsBeforeGuard(of: reenteredCall, sharedBodyFillKeys: [], spelledCall: nil, namesInScope: namesInScope, childPlaces: childPlaces, fillVariantsByCaseKey: [:], typesDeclaredEscapingOf: typesDeclaredEscapingOf, reenteredCalls: reenteredCalls, variants: variants, functionsClosedOnOutsideOf: functionsClosedOnOutsideOf, in: world)
		}
		// The call names the mock's guard after its fills. A call inside a fill's tree that declares no fill of its own, whose
		// builders re-enter the enclosing call's functions (`PublicMockEnclosingCalls`), names none, as 2.4.5 writes such a
		// call, even where it declares a level function of its own around a re-entry: the enclosing call's guard is named first.
		let declaresFillOfItsOwn = records.fills.contains { fill in childPlaces.contains { $0.declaration == fill.facts.declaration } }
		let reentersEnclosingFunctionsOnly = !declaresFillOfItsOwn && isInsideFillTree
		record.callFields = CallFields(leadingStatement: reentersEnclosingFunctionsOnly ? nil : CallGuard(calledType: calledType, guardTypeName: call.guardTypeName, comment: call.comment), closureArguments: [])
		var alias = AliasPlaceRecord(property: record.property, fulfillingProperty: nil, text: "", reads: reads)
		alias.declaredFunctionNames = [record.functionName]
		// A receive the call binds again under its label is bound after the mock's guard, before the call passes it, as the
		// walk bound it.
		alias.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: loopRebindings + reenteredStatements + statements, statementsAfterLeadingStatement: receivesBoundAgain.map(\.place))
		if let placeKey {
			SpelledFillRecording.continuation?.yield(.placeRecord(placeKey, record: alias))
		}
		return alias
	}

	/// The variant of its fill's node each case of the call `declaration`, reached as `variant`, reaches on its first edge: the
	/// place its fill's function is laid out from. A row of the mock worlds' shared graph holds no such call
	/// (`NodeRecordSources.wholeWorld`).
	private static func fillVariantsByCaseKey(of declaration: DeclarationID, variant: VariantID, in world: some NodeRecordWholeWorld) -> [String: VariantID] {
		let scope = world.scope(of: declaration)
		let edges = world.edges(from: declaration)
		var fillVariantsByCaseKey = [String: VariantID]()
		for (offset, callee) in world.calls(of: variant).enumerated() {
			let edge = edges.startIndex + offset
			for fillIndex in world.fillIndices(ofEdgesIn: edge..<(edge + 1)) {
				let caseKey = ScopeGenerator.fillCaseKey(of: scope.hole(ofArgumentAt: Int(world.fill(fillIndex).holeIndex)))
				if fillVariantsByCaseKey[caseKey] == nil {
					fillVariantsByCaseKey[caseKey] = callee
				}
			}
		}
		return fillVariantsByCaseKey
	}

	/// The statements a call spelled in place declares before its guard: each fill that declares a function, in the order
	/// the call's body builds the fills' nodes, then the call's level functions, each member that holds a fill's body
	/// holding it. A fill's function is read from the module's store where the call's part is shared (`sharedFunctionCode`),
	/// and a fill among `sharedBodyFillKeys` calls the body it may share with another fill of the world.
	private static func statementsBeforeGuard(
		of records: PublicMockFilledCallRecords,
		sharedBodyFillKeys: Set<String>,
		spelledCall: SpelledCallKey?,
		namesInScope: Set<String>,
		childPlaces: [(declaration: DeclarationID, variant: VariantID, place: GeneratedCode)],
		fillVariantsByCaseKey: [String: VariantID],
		typesDeclaredEscapingOf: (DeclarationID) -> Set<TypeDescription>,
		reenteredCalls: [String: AliasPlaceRecord] = [:],
		variants: [CycleVariantRecord],
		functionsClosedOnOutsideOf: (VariantID) -> Set<String>,
		in world: some NodeRecordSources,
	) throws(NodeRecordRefusal) -> [GeneratedCode] {
		GenerationWork.record(1, by: .spellingFilledCallStatements)
		let indent = ScopeGenerator.standardIndent
		let fillsByDeclaration = Dictionary(grouping: records.fills, by: \.facts.declaration)
		// The functions the store holds for the call, read once for the call.
		let storedFills = spelledCall.map { world.publicMockCallParts.spelledFills(of: $0) } ?? [:]
		var statements = [GeneratedCode]()
		var inlinedFillBodies = [String: [String]]()
		// A fill node one case stands for on several routes is among the call's children once per route, and its fill is
		// declared once, at the first. A node two cases fill, one built in a `@Sendable` function and one not, is among them
		// once per variant: each case's fill is laid out from the variant its own edge reaches, whose places read that case's
		// scope values (`fillVariantsByCaseKey(of:variant:in:)`).
		let childVariants = Set(childPlaces.map(\.variant))
		var declaredFillKeys = Set<String>()
		for child in childPlaces {
			for fill in fillsByDeclaration[child.declaration] ?? [] where (fillVariantsByCaseKey[ScopeGenerator.fillCaseKey(of: fill.facts.hole)].map { $0 == child.variant || !childVariants.contains($0) } ?? true) && declaredFillKeys.insert(fill.facts.key).inserted {
				let typesEscaping = typesDeclaredEscapingOf(fill.facts.declaration)
				let variants = Self.variants(variants, readingOptionalWrappersOf: fill.outerDeclarations)
				// The functions of the root's places the fill's tree closes cycles on by name (`functionsClosedOnOutsideOf`).
				let outside = functionsClosedOnOutsideOf(child.variant)
				if records.inlinedFillKeys.contains(fill.facts.key),
				   let inlinedFill = try ScopeGenerator.FillDispatcher.InlinedFill(hole: fill.facts.hole, carrierUse: fill.facts.carrierUse, builtProperty: world.property(of: fill.facts.declaration), code: fill.functionLines(place: child.place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, functionsDeclaredOutside: outside, reenteredCalls: reenteredCalls, variants: variants).map { indent + $0 }.joined(separator: "\n"), leadingMemberWhitespace: indent)
				{
					inlinedFillBodies[fill.facts.key] = inlinedFill.body
				} else if sharedBodyFillKeys.contains(fill.facts.key) {
					GenerationWork.record(1, by: .spellingFillFunction)
					try statements.append(.indented(fill.sharedBodyFunctionCode(place: child.place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, functionsDeclaredOutside: outside, variants: variants), by: indent))
				} else {
					try statements.append(.indented(sharedFunctionCode(of: fill, place: child.place, spelledCall: spelledCall, storedFills: storedFills, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, functionsDeclaredOutside: outside, reenteredCalls: reenteredCalls, variants: variants, in: world), by: indent))
				}
			}
		}
		statements += records.levelFunctions.declarations(indent: indent, inlinedFillBodies: inlinedFillBodies).map(GeneratedCode.text)
		return statements
	}

	/// `fill`'s function, spelled with `place` and the other inputs, read from `storedFills`, the module's store for the call,
	/// where the first root of the call's key spelled it with equal inputs (`SpelledCallKey`, `SpelledFillKey`), so that a
	/// call many roots make spells each fill once for the module. Where `spelledCall` is `nil` the call's part is the root's
	/// own, and the root spells it. A root that spells it records it while the driver collects the first roots' functions
	/// (`SpelledFillRecording`).
	private static func sharedFunctionCode(of fill: FilledCallRecords.Fill, place: GeneratedCode, spelledCall: SpelledCallKey?, storedFills: [SpelledFillKey: GeneratedCode], typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, functionsDeclaredOutside: Set<String>, reenteredCalls: [String: AliasPlaceRecord], variants: [CycleVariantRecord], in world: some NodeRecordSources) throws(NodeRecordRefusal) -> GeneratedCode {
		guard let spelledCall else {
			GenerationWork.record(1, by: .spellingFillFunction)
			return try fill.functionCode(place: place, typesDeclaredEscaping: typesDeclaredEscaping, namesInScope: namesInScope, functionsDeclaredOutside: functionsDeclaredOutside, reenteredCalls: reenteredCalls, variants: variants)
		}
		let key = SpelledFillKey(fill: fill.facts.key, fillRecord: world.scope(of: fill.facts.declaration).identity, typesDeclaredEscaping: typesDeclaredEscaping)
		if let code = storedFills[key] {
			return code
		} else {
			GenerationWork.record(1, by: .spellingFillFunction)
			let code = try fill.functionCode(place: place, typesDeclaredEscaping: typesDeclaredEscaping, namesInScope: namesInScope, reenteredCalls: reenteredCalls, variants: variants)
			SpelledFillRecording.continuation?.yield(.fill(call: spelledCall, fill: key, code: code))
			return code
		}
	}
}

extension AliasPlaceRecord {
	/// This record of a call spelled in place, with a node of the plan of its own (`BuiltPlaceRecord.node`): a root that
	/// reads a record another root made (`MockWorldsCallParts.placeRecord(of:)`) places it as a node of its own plan,
	/// which no other place of that plan shares.
	fileprivate var withPlanNodeOfItsOwn: AliasPlaceRecord {
		guard let call else { return self }
		var record = call.record
		record.node = PlanNode()
		var copy = self
		copy.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: call.statementsBeforeLeadingStatement, statementsAfterLeadingStatement: call.statementsAfterLeadingStatement)
		return copy
	}
}
