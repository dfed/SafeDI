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

/// What one fill of a root's seam call binds, takes and reads, made from the world's facts alone (step 3, row 2): its
/// identity, the case values it binds, what it takes after them, what it reads of the caller's scope, and whether its body
/// declares a function. Keyed by the fill's key, never by a name.
struct FillFacts: Sendable {
	/// One label the fill reads of the caller's scope, through the root dispatcher.
	struct CallerRead: Sendable {
		let label: String
		/// Whether a read of the fill's tree requires it, so the fill takes it non-optional.
		let isRequired: Bool
	}

	/// The fill's key (`ScopeGenerator.fillKey(of:)`).
	let key: String
	/// The fill's node.
	private(set) var declaration: DeclarationID
	/// The stem the fill's function is named from, which `FillNames` claims a name from.
	let functionNameStem: String
	/// The place the fill fills, its case's first.
	let hole: SeamSignature.Hole
	/// The labels the fill's tree reads that some place of its case, on some route to it, declares where the place cannot
	/// carry it: after the site, on a cycle's re-entry, behind a field, or outside a `@Sendable` function the place is
	/// inside (the places' `Hole.uncarriedDeclarations`, `cycleReentryDeclarations` and `declarationsHiddenByFields`, and
	/// each route's answers where the called seam nests its places by type), as `validateFills` judges each. A receive only
	/// if available of one is no receive nothing answers (`OnlyIfAvailableAnswers.unavailablePropertiesAnsweredByNothing(of:)`).
	var labelsDeclaredOutOfReachAtPlaces: Set<String> = []
	/// The labels whose fields differ, between the places of the fill's case, in forms one value cannot carry, as
	/// `validateFills` finds them over the routes to those places (`fieldFormsDifferBetweenPlaces`), which
	/// `FillFindingFacts.mayBeReported(_:in:)` reads.
	var irreconcilableLabels: Set<String> = []
	/// Whether the places of the fill's case, nested by type, come from both of the inner seam's root enums, plain and
	/// `@Sendable`: where the fill's tree builds a place or passes one up, one function could hand only one of the two
	/// scope values the root enums' dispatchers hold (`placeInsideFillOfCaseOfBothRootEnums`).
	var placesComeFromBothRootEnums = false
	/// The labels the fill's tree reads that a field it declares holds in none of the forms it reads, which hides the
	/// caller's declaration of the label from the tree, as the fill's generator declares every field it binds.
	var labelsHiddenByFieldsOfOtherForms: Set<String> = []
	/// The labels a hand-written mock in the fill's tree passes the value of its own name (`labelsPassedTheirOwnName(beneath:in:)`),
	/// which no declaration above the fill need answer: the walk passes the bare name, in a build that compiles no generated mock.
	var labelsPassedTheirOwnName: Set<String> = []
	/// How a member of the seam's carrier takes the case's values, where it does.
	let carrierUse: SeamCarrierValues.Use?
	/// Whether the fill takes each field of its payload by itself: one that returns its wrapper's builder.
	let takesPayloadFields: Bool
	/// The labels of the fields the fill binds before its tree, read or not.
	let boundLabels: [String]
	/// The labels of the fields the fill binds, in field order.
	let bound: [String]
	/// The labels of the fields the fill binds as a deferred parameter's memo (`Field.bindsMemo`).
	let memoBoundLabels: Set<String>
	/// The labels of `memoBoundLabels` whose memo is `@Sendable`.
	var sendableMemoBoundLabels: Set<String> = []
	/// What the fill takes after its case's values, in order (`ScopeGenerator.fillParameterFields`).
	let parametersTaken: [SeamSignature.Hole.Field]
	/// What a level function's member hands the fill (`ScopeGenerator.fillMemberParameterFields(takingPayloadFields:)`):
	/// the payload's fields first where `takesPayloadFields`, then `parametersTaken`.
	let memberParameters: [SeamSignature.Hole.Field]
	/// The payload's fields a member hands the fill where it takes them by itself, which `memberParameters` lead with where
	/// `takesPayloadFields`: a call's override closure hands them to a fill that does not (`publicMockOverrideBuilders`).
	let payloadFields: [SeamSignature.Hole.Field]
	/// What the fill reads of the caller's scope, by label, in label order.
	let callerReads: [CallerRead]
	/// The parameter the fill takes for each of `callerReads`, in their order.
	let parametersTakenOfCallerReads: [Property]
	/// The labels the fill's tree reads from above it, sorted.
	let readLabels: [String]
	/// The labels the fill's tree reads or declares, which its scope parameter is named apart from, sorted.
	let labelsReadOrDeclared: [String]
	/// The labels of `readLabels` whose value the fill's tree is handed, from its case, its parameters or the caller's scope,
	/// as the tree's fill receives them (`ScopeGenerator.receivedProperties`): all but the label of the property the fill
	/// builds, which a receive of it, or of its instance, only if available finds still being built and is passed `nil`.
	var labelsReceived: Set<String> {
		Set(readLabels).subtracting([hole.property.label])
	}

	/// Whether the fill's body declares a function (`FillEmissionDecisions.Fill.declaresFunction`).
	let declaresFunction: Bool
	/// Whether the fill's tree receives a label it is handed in a form nothing it is handed gives, such as the
	/// `SendableLazilyInstantiated` of a label whose `@Sendable` memo it binds no memo of, which reads the caller's
	/// declaration (`FillEmissionDecisions.Fill.readsCallersFormOfHandedLabel`).
	var readsCallersFormOfHandedLabel = false
	/// The labels of the fill's deferred parameters' fields it binds from its struct, since a call inside a fill of its call
	/// builds the call's seam again beneath another declaration of them (`deferredLabelsHiddenByReenteringCalls`): the root
	/// dispatcher hands the fill the case's value of each, never the caller's.
	var deferredLabelsHiddenByReenteringCalls = Set<String>()
	/// Whether the property the fill builds is a constant.
	let returnsBoundValue: Bool
	/// Whether the fill's tree reads the inner-scope levels it is offered (`FillInnerScopes`): never, for a fill of a
	/// root's call that holds no call of its own (`NodeRecordRefusal.fillHoldsCall`), since only a seam's own tree holds its
	/// hole sites.
	let readsInnerScopes: Bool
	/// The structs of levels the fill takes on a carried route (`FillCallerReads.innerScopeParameters`), the last of
	/// `parametersTaken`; empty where it reads none.
	let innerScopeParameters: [SeamSignature.Hole.Field]

	/// The facts of a call's fills, or why node records leave them to the tree.
	enum OfCall {
		case facts([FillFacts])
		case refused(NodeRecordRefusal)

		/// The facts of each fill, for a caller that throws the refusal.
		func facts() throws(NodeRecordRefusal) -> [FillFacts] {
			switch self {
			case let .facts(facts):
				facts
			case let .refused(refusal):
				throw refusal
			}
		}
	}

	/// These facts of the same fill where its node is `declaration`: the fill of a call another world made the facts in, met
	/// in this world at the call of the same key (`MockWorldsCallParts`).
	func at(_ declaration: DeclarationID) -> FillFacts {
		var facts = self
		facts.declaration = declaration
		return facts
	}

	/// The node of each fill `call` passes, by the key of the place it fills: the hole argument the world records for each
	/// fill edge (`TypeFactsFill.holeIndex`), never a position among the fills; or `nil` where two fills share a key or a
	/// fill edge passes a place up, a world node records do not model.
	/// - Parameter holeArguments: The call's hole arguments (`ConstructionScope.holeArguments`), made once by the caller.
	static func fillNodesByKey(of call: DeclarationID, holeArguments: [ConstructionScope.HoleArgument], in world: TypeFactsGraph) -> [String: DeclarationID]? {
		let edges = world.edges(from: call)
		var fillNodeByKey = [String: DeclarationID]()
		for index in world.fillIndices(ofEdgesIn: edges.indices) {
			let worldFill = world.fill(index)
			// Neither subscript can trap: the world makes a fill of each `.fill` among this call's `holeArguments`, recording its
			// index there as `holeIndex` (`TypeFactsGraph`), and `fillIndices(ofEdgesIn:)` returns only fills whose edge is
			// among `edges`.
			guard case let .fill(hole, _, _) = holeArguments[Int(worldFill.holeIndex)], fillNodeByKey.updateValue(edges[Int(worldFill.edge)], forKey: ScopeGenerator.fillKey(of: hole)) == nil else { return nil }
		}
		return fillNodeByKey
	}

	/// The number of variants of each declaration of `world`.
	static func routeCounts(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount) -> [Int] {
		GenerationWork.record(world.variantCount, by: .countingRoutesOfDeclarations)
		var counts = [Int](repeating: 0, count: world.declarationCount)
		for variant in 0..<Int32(world.variantCount) {
			counts[Int(world.declaration(of: variant))] += 1
		}
		return counts
	}

	/// The facts of each fill of `call` that generates code, in the order of the call's fill arguments, or why node records
	/// leave the call's fills to the tree.
	/// - Parameters:
	///   - levelsOfCallingTree: The call's path from the root of the tree whose holes its fills read the levels of, and those
	///     holes (`FillInnerScopes.levelsOfCallingTree`): a public mock's tree built with its builders. `nil` where the fills
	///     read no level of a calling tree.
	///   - enclosing: What the calls whose fills hold the call declare (`EnclosingFilledCalls`): the call makes no facts of a
	///     fill one of them declares, which it passes by name.
	///   - madeDispatchers: The call's dispatchers its records made already (`FillDispatchers.unnamed(of:in:innerScopes:enclosing:)`),
	///     which the call's fills read rather than the tree's pass finding them again; `nil` where the pass finds them.
	static func of(call: DeclarationID, in world: TypeFactsGraph, levelsOfCallingTree: (callPath: [Property], seamHoles: SeamHoles)? = nil, enclosing: EnclosingFilledCalls = EnclosingFilledCalls(), madeDispatchers: [ScopeGenerator.FillDispatcher]? = nil) -> OfCall {
		let scope = world.scope(of: call)
		// Made once: `ConstructionScope.holeArguments` makes each argument's scope from the table every time it is read, so
		// reading it for each of a call's fills grew with the square of the call's places.
		let holeArguments = scope.holeArguments
		let callersNearestDeclarations = scope.publicMockCall.map { callerDeclarations(of: call, handing: $0, in: world) } ?? NearestDeclarations()
		func makeCallFills(labelsReadOnlyAsPlaceField: [String: Set<String>], sendableWrapperReads: [String: [String: Property]] = [:]) -> ScopeGeneratorUnderConstruction.CallFills {
			ScopeGeneratorUnderConstruction.callFills(
				of: scope,
				holeArguments: holeArguments,
				callPath: levelsOfCallingTree?.callPath ?? [],
				enclosingFills: enclosing.functionNameByKey,
				enclosingFillNames: .init(Set(enclosing.names)),
				enclosingCarriedInnerScopes: enclosing.carriedInnerScopesByKey,
				seamHoles: levelsOfCallingTree?.seamHoles ?? SeamHoles(),
				childNearestDeclarations: callersNearestDeclarations,
				fillLabelsReadOnlyAsPlaceField: labelsReadOnlyAsPlaceField,
				fillSendableWrapperReads: sendableWrapperReads,
				madeDispatchers: madeDispatchers,
			)
		}
		var callFills = makeCallFills(labelsReadOnlyAsPlaceField: [:])
		let edges = world.edges(from: call)
		// The memos the world found each fill takes (`TypeFactsGraph.fillHandedMemos`), by the key of the place it fills,
		// which leave out a label the fill's tree reads only as its place's own field of it, as the tree's pass before does
		// (`ScopeGenerator.fillLabelsReadOnlyAsPlaceField`): the levels then hand that field on past the deferring seam.
		var worldMemosByKey = [String: [String: ScopeGenerator.FillDispatcher.HandedMemo]]()
		var fillPlaces = [(hole: SeamSignature.Hole, node: DeclarationID)]()
		for index in world.fillIndices(ofEdgesIn: edges.indices) {
			let worldFill = world.fill(index)
			guard case let .fill(hole, _, _) = holeArguments[Int(worldFill.holeIndex)] else { continue }
			fillPlaces.append((hole, edges[Int(worldFill.edge)]))
			guard worldFill.handedMemoCount > 0 else { continue }
			var memoByLabel = [String: ScopeGenerator.FillDispatcher.HandedMemo]()
			for memo in world.fillHandedMemos[Int(worldFill.handedMemoStart)..<Int(worldFill.handedMemoStart + worldFill.handedMemoCount)] {
				memoByLabel[world.labelTexts[Int(memo.label)]] = ScopeGenerator.FillDispatcher.HandedMemo(property: world.propertyTable[Int(memo.property)], deferral: memo.deferral)
			}
			worldMemosByKey[ScopeGenerator.fillKey(of: hole)] = memoByLabel
		}
		GenerationWork.record(fillPlaces.count, by: .readingHandedMemosOfFilledCall)
		let labelsHandedAsMemo = Set(callFills.fills.flatMap(\.fill.labelsHandedAsMemo))
		var labelsReadOnlyAsPlaceField = [String: Set<String>]()
		for (fill, _, _) in callFills.fills where fill.emitsCode {
			for label in fill.labelsHandedAsMemo where worldMemosByKey[fill.key]?[label] == nil {
				labelsReadOnlyAsPlaceField[fill.key, default: []].insert(label)
			}
		}
		if !labelsReadOnlyAsPlaceField.isEmpty {
			callFills = makeCallFills(labelsReadOnlyAsPlaceField: labelsReadOnlyAsPlaceField)
		}
		// A fill handed a memo where a `@Sendable` function is involved keeps its tree (`NodeRecordRefusal.fillHandedSendableMemo`).
		// Every deferral of a deferred field some case carries, then of a memo some fill takes.
		var memoDeferrals = [SeamSignature.Parameter.Deferral]()
		for dispatcher in callFills.dispatchers {
			for dispatcherCase in dispatcher.cases where dispatcherCase.carriesDeferredFields {
				for field in dispatcherCase.values ?? [] where field.isDeferredParameter {
					memoDeferrals.append(field.deferral)
				}
			}
		}
		for memos in worldMemosByKey.values {
			memoDeferrals += memos.values.map(\.deferral)
		}
		if !memoDeferrals.isEmpty {
			// A memo that is `@Sendable`, carried in a case's struct or handed to a fill, is bound as the memo, which a `@Sendable`
			// function in the fill's tree captures, as the tree does (`Scope.fillUnderConstruction`'s `isBoundByValue`). A
			// `LazilyInstantiated` memo read inside a `@Sendable` function is bound by value instead, as the tree binds it
			// (`ScopeGenerator.fillDeferredLabelsReadInsideSendableFunction`), from the labels the fill's tree reads inside one
			// (`labelsReadInsideSendableFunction(beneath:among:in:)`). The call's fills keep their tree where a `@Sendable`
			// builder builds a place whose fill is handed a memo. A place the `@Sendable` builder builds whose fill is handed
			// none binds nothing of a memo: its case carries no values.
			// A fill's tree that reads the caller's `SendableLazilyInstantiated` of a label it takes a `@Sendable` memo of reads
			// that memo as the wrapper, as the tree's pass before finds (`ScopeGenerator.fillSendableWrapperReads`), so its
			// dispatchers hand the caller's wrapper itself, where its tree reads the label's value too. A fill handed no memo of
			// the label reads the caller's declaration of the wrapper. A read of any other `Sendable` wrapper of a label the fill
			// is handed a memo of keeps the tree.
			var sendableWrapperReads = [String: [String: Property]]()
			// Walked only for a call that hands a memo, each fill's tree once. A place of a case nested by type whose fill is
			// another place's, which generates the case's code (`ScopeGenerator.caseFields(of:)`), is that fill's: the memos
			// the world finds for the generating fill are the case's.
			let keysGeneratingCode = Set(callFills.fills.filter(\.fill.emitsCode).map(\.fill.key))
			for place in fillPlaces where keysGeneratingCode.contains(ScopeGenerator.fillKey(of: place.hole)) {
				let key = ScopeGenerator.fillKey(of: place.hole)
				let handedMemos = worldMemosByKey[key] ?? [:]
				let isBuiltBySendableBuilder = place.hole.enumPlace?.isBuiltBySendableBuilder == true
				guard !isBuiltBySendableBuilder || handedMemos.isEmpty else { return .refused(.fillHandedSendableMemo) }
				let sendableMemoLabels = Set(handedMemos.filter { $0.value.deferral == .deferred(isSendable: true) }.keys)
				let wrapperReads = Self.sendableWrapperReads(beneath: place.node, ofLabels: labelsHandedAsMemo, in: world)
				// A fill handed a `@Sendable` memo of a label whose tree reads only its `SendableLazilyInstantiated`, never its
				// value, binds no memo of it and reads the caller's declaration of the wrapper, as the tree's fill does
				// (`FillFacts.readsCallersFormOfHandedLabel`).
				let readsTakenMemo = { (read: Property) in sendableMemoLabels.contains(read.label) && read.propertyType == .sendableLazilyInstantiated && !read.typeDescription.isOptional }
				// A fill whose tree reads a label only as `SendableLazilyInstantiated`, optional or not, never its value, reads the
				// caller's declaration of the wrapper, as the tree's fill does: where it is handed no memo of the label, which
				// another fill of the call is handed, and where it is handed a `LazilyInstantiated` memo, which no read of its tree
				// takes, so it binds none (`memoFieldsNotRead`). One whose tree reads the value too takes the wrapper
				// from its dispatcher, which records do not model.
				let labelsReadOnlyAsWrapper = Set(wrapperReads.map(\.label)).subtracting(Self.receivedForms(beneath: place.node, ofLabels: Set(wrapperReads.map(\.label)), in: world).filter { !readsTakenMemo($0) && $0.propertyType != .sendableLazilyInstantiated }.map(\.label))
				let readsCallersWrapper = { (read: Property) in
					labelsReadOnlyAsWrapper.contains(read.label) && (handedMemos[read.label] == nil || (handedMemos[read.label]?.deferral == .deferred(isSendable: false) && !read.typeDescription.isOptional))
				}
				guard wrapperReads.allSatisfy({ readsTakenMemo($0) || readsCallersWrapper($0) }) else {
					return .refused(refusal(ofHandedMemoBeneath: call, in: world))
				}
				let instancePropertyByLabel = ScopeGenerator.FillDispatcher.sendableWrapperReads(ofLabelsHandedAsMemo: sendableMemoLabels, labelsReadOnlyAsPlaceField: labelsReadOnlyAsPlaceField[key] ?? [], among: wrapperReads)
				if !instancePropertyByLabel.isEmpty {
					sendableWrapperReads[key] = instancePropertyByLabel
				}
			}
			if !sendableWrapperReads.isEmpty {
				callFills = makeCallFills(labelsReadOnlyAsPlaceField: labelsReadOnlyAsPlaceField, sendableWrapperReads: sendableWrapperReads)
			}
		}
		// A key is a place's (its site path), so two fills of one key, or a fill with no node, is a world node records do not
		// model, which keeps its tree.
		guard let fillNodeByKey = fillNodesByKey(of: call, holeArguments: holeArguments, in: world) else { return .refused(.fill) }
		guard let sharingOneForm = takingOneFormOnEachNode(callFills, fillNodeByKey: fillNodeByKey, call: call, in: world) else { return .refused(.fillHoldsCall) }
		callFills = sharingOneForm
		var allFacts = [FillFacts]()
		// The fills a call in a fill's tree passes by name, which it re-enters: this call's and those enclosing it.
		var keysDeclaredAbove = Set(callFills.fills.map(\.fill.key))
		keysDeclaredAbove.formUnion(enclosing.functionNameByKey.keys)
		var reenteringFills = [(fill: ScopeGeneratorUnderConstruction.Fill, node: DeclarationID, formsRead: Set<Property>?, readsInnerScopes: Bool, labelsBoundByValue: Set<String>, index: Int)]()
		for (fill, _, _) in callFills.fills where fill.emitsCode {
			guard let fillNode = fillNodeByKey[fill.key] else { return .refused(.fill) }
			// A public mock's root binds a value again in the forms its tree reads, so a level can hold a label in a form the
			// fill's tree does not read, which the fill then reads from the caller: the forms it reads decide what it binds.
			let formsRead = scope.publicMockCall == nil ? nil : scope.fillReceivedProperties[fill.hole.site] ?? []
			// A `LazilyInstantiated` memo the fill binds from the struct, which its tree reads inside a `@Sendable` function, it
			// binds by value instead, as the tree does (`ScopeGenerator.fillDeferredLabelsReadInsideSendableFunction`).
			let nonSendableMemoLabels = Set(fill.fields.filter { $0.deferral == .deferred(isSendable: false) && (fill.hole.innerSeamType != nil || fill.labelsHandedAsMemo.contains($0.property.label)) }.map(\.property.label))
			var labelsBoundByValue = Set<String>()
			if !nonSendableMemoLabels.isEmpty {
				guard let labelsReadInsideSendableFunction = labelsReadInsideSendableFunction(beneath: fillNode, among: nonSendableMemoLabels, in: world) else { return .refused(refusal(ofHandedMemoBeneath: call, in: world)) }
				labelsBoundByValue = labelsReadInsideSendableFunction
			}
			let fillReadsInnerScopes = readsInnerScopes(fillNode, in: world, readsCallingTreesLevels: levelsOfCallingTree != nil, keysDeclaredAbove: keysDeclaredAbove)
			if holdsCallReentering(call, beneath: fillNode, in: world) {
				reenteringFills.append((fill, fillNode, formsRead, fillReadsInnerScopes, labelsBoundByValue, allFacts.count))
			}
			allFacts.append(facts(of: fill, node: fillNode, call: call, readingForms: formsRead, in: world, readsInnerScopes: fillReadsInnerScopes, labelsBoundByValue: labelsBoundByValue, labelsHandedToReenteredFunctions: []))
		}
		// A call in a fill's tree that re-enters this call's root level functions hands each the fill's value of every label it
		// takes non-optional, which a fill of the call reads required (`PublicMockLevelFunctions.Reentry`): the fill takes that
		// value required too, whatever its own tree reads of it, as the walk's pass before found it. Each such fill's facts are
		// made again until the labels settle, since what it takes is among what the functions take.
		var labelsHandedToReenteredFunctions = Set<String>()
		while !reenteringFills.isEmpty {
			let required = Set(allFacts.flatMap { $0.callerReads.filter(\.isRequired).map(\.label) })
			guard required != labelsHandedToReenteredFunctions else { break }
			labelsHandedToReenteredFunctions = required
			for reentering in reenteringFills {
				allFacts[reentering.index] = facts(of: reentering.fill, node: reentering.node, call: call, readingForms: reentering.formsRead, in: world, readsInnerScopes: reentering.readsInnerScopes, labelsBoundByValue: reentering.labelsBoundByValue, labelsHandedToReenteredFunctions: labelsHandedToReenteredFunctions)
			}
		}
		return .facts(allFacts)
	}

	/// Whether the tree beneath `node`, a fill of `call`, holds a call of another module's public mock that re-enters a root
	/// level function `call` declares (`FillInnerScopes.reentersEnclosingCall(_:ancestors:in:)`).
	private static func holdsCallReentering(_ call: DeclarationID, beneath node: DeclarationID, in world: TypeFactsGraph) -> Bool {
		var pending = Array(world.edges(from: node))
		var seen = Set<DeclarationID>()
		while let declaration = pending.popLast() {
			guard seen.insert(declaration).inserted else { continue }
			if world.construction(of: declaration) == .publicMockCall, FillInnerScopes.reentersEnclosingCall(declaration, ancestors: [call], in: world) {
				return true
			}
			pending.append(contentsOf: world.edges(from: declaration))
		}
		return false
	}

	/// The caller's nearest declarations of the values `publicMockCall`, the call of another module's public mock at `call`,
	/// hands the called mock from the caller's scope, each the property a scope above the call instantiates, is forwarded or
	/// aliases, bound under its label, as the tree's walk holds them where it makes the call's fills (`Scope`'s
	/// `callersOwnLabels(amongLabelsOf:carrying:at:reading:handedFrom:by:whereFillsReenterCall:)`). A fill reads such a
	/// value of the caller's own from that declaration, which its function captures. A label that reaches a mock's root,
	/// which binds what its tree receives, or a child it promotes, apart from its label or under it in a form other than the
	/// one the call hands, is declared by those bindings (`mockRootBindings(ofLabel:in:)`), each the declaration of the forms
	/// it alone provides, as the walk's root held them. A label the mock's root receives and promotes as one child bound under its label is declared by that child
	/// (`mockRootPromotedChild(ofLabel:binder:in:)`), which the walk's root holds under the label. A label whose routes to
	/// the call meet different declarations, or that reaches a root that binds it neither apart nor as such a child, has
	/// none here: its fill keeps its field, which the records refuse where the fill reads the caller's own value
	/// (`NodeRecordRefusal.fillReadsCallersOwnValue`).
	static func callerDeclarations(of call: DeclarationID, handing publicMockCall: PublicMockCall, in world: TypeFactsGraph) -> NearestDeclarations {
		var declarations = NearestDeclarations()
		for parameter in publicMockCall.passedParameters where parameter.builder == nil && parameter.dependency.source.isReceived {
			let label = parameter.dependency.property.label
			var declared = Set<Property>()
			var declaredByMockRoot = [Property]()
			var answered = true
			var pending = world.parents(of: call).map(\.parent)
			var visited = Set(pending)
			// A scope that receives the label, or declares nothing of it, sees its parents' declaration.
			func climb(from binder: DeclarationID) {
				let parents = world.parents(of: binder).map(\.parent)
				answered = !parents.isEmpty
				for parent in parents where visited.insert(parent).inserted {
					pending.append(parent)
				}
			}
			while answered, let binder = pending.popLast() {
				// A root that binds the label under it in the form the call hands the called mock hands that copy, which the
				// fill reads as the tree's does: only a binding apart, or one of another form, declares it here.
				let rootBindings = binder == world.rootDeclaration ? mockRootBindings(ofLabel: label, in: world).filter { $0 != parameter.dependency.property.asUnwrappedProperty || world.rootLevelNames.bindingNameApart(of: $0) != nil } : []
				guard rootBindings.isEmpty else {
					declaredByMockRoot = rootBindings
					continue
				}
				guard let dependency = world.scope(of: binder).instantiable.dependencies.first(where: { $0.property.label == label }) else {
					climb(from: binder)
					continue
				}
				switch dependency.source {
				case .instantiated, .forwarded, .aliased:
					// An alias binds its label to the value it is fulfilled by, as `let service: Service = liveService`.
					declared.insert(dependency.property)
				case .received:
					// A mock's root binds a child it promotes for what its type receives under the label, which the tree's
					// walk reads as the caller's declaration there.
					if let promoted = mockRootPromotedChild(ofLabel: label, binder: binder, in: world) {
						declared.insert(promoted)
					} else {
						climb(from: binder)
					}
				}
			}
			guard answered else { continue }
			if declared.isEmpty, !declaredByMockRoot.isEmpty {
				declarations.replace(eachOf: declaredByMockRoot, ofLabel: label)
			} else if declaredByMockRoot.isEmpty, declared.count == 1, let property = declared.first {
				declarations.replace(property, providing: Set(CycleParameter.forms(providedBy: property)))
			}
		}
		return declarations
	}

	/// The one child of `label` a mock's root promotes, where `binder` is that root: it binds the child under its label,
	/// since a child bound apart is among `mockRootBindingsApart(ofLabel:in:)`. `nil` in any other world or scope.
	static func mockRootPromotedChild(ofLabel label: String, binder: DeclarationID, in world: TypeFactsGraph) -> Property? {
		guard world.isMockWorld, binder == world.rootDeclaration else { return nil }
		let promoted = world.edges(from: binder).filter { world.construction(of: $0) != .fill }.compactMap { world.property(of: $0) }.filter { $0.label == label }
		return promoted.count == 1 ? promoted.first : nil
	}

	/// What a mock's root binds of `label`, once each, in `Property` order: what its type receives of the label, and each child
	/// of the label it promotes, under its label or a name of its own (`MockRootNames.bindingNameApart(of:)`). Empty in any
	/// other world.
	static func mockRootBindings(ofLabel label: String, in world: TypeFactsGraph) -> [Property] {
		guard world.isMockWorld else { return [] }
		let received = world.scope(of: world.rootDeclaration).instantiable.dependencies.filter { $0.source.isReceived && $0.property.label == label }.map(\.property)
		let promoted = world.edges(from: world.rootDeclaration).filter { world.construction(of: $0) != .fill }.compactMap { world.property(of: $0) }.filter { $0.label == label }
		return Set(received + promoted).sorted()
	}

	/// What a mock's root binds of `label` apart from it (`mockRootBindings(ofLabel:in:)`), under a name of its own.
	static func mockRootBindingsApart(ofLabel label: String, in world: TypeFactsGraph) -> [Property] {
		mockRootBindings(ofLabel: label, in: world).filter { world.rootLevelNames.bindingNameApart(of: $0) != nil }
	}

	/// `callFills` where the fills of one node take each label of their caller in one form, where the world lays the node
	/// out once, as one variant, for every case that fills it: a label some fill of the node takes as its
	/// `LazilyInstantiated` wrapper, every fill of the node that takes the label's value takes that wrapper instead, its
	/// dispatcher wrapping the value it holds (`FillDispatcher.HandedSource.handed(to:capturingExpression:)`), which builds
	/// nothing. A seam call inside the node reads the label in its variant's form (`FillCallerSources.nearestDeclaration(of:above:)`),
	/// so a fill taking the value would hand that call the wrapper's instance it does not have (graph fuzzer seed 1209). The
	/// form is the wrapper wherever any fill takes it, whatever order the fills come in. A node laid out as a variant per
	/// case reads each case's own form, and keeps it, as does a node that holds no seam call, whose body reads each label
	/// from its function's own parameter, and an optional wrapper, which an only-if-available read takes. `nil` where the node's fills take two wrappers of such a label, or the
	/// call is built inside a `@Sendable` function and the wrapper is a plain `LazilyInstantiated`, which that function
	/// cannot capture: node records refuse both. A `SendableLazilyInstantiated` wrapper is captured there as any value is.
	private static func takingOneFormOnEachNode(_ callFills: ScopeGeneratorUnderConstruction.CallFills, fillNodeByKey: [String: DeclarationID], call: DeclarationID, in world: TypeFactsGraph) -> ScopeGeneratorUnderConstruction.CallFills? {
		var indicesByNode = [DeclarationID: [Int]]()
		for index in callFills.fills.indices where callFills.fills[index].fill.emitsCode {
			guard let node = fillNodeByKey[callFills.fills[index].fill.key] else { continue }
			indicesByNode[node, default: []].append(index)
		}
		var callFills = callFills
		for (node, indices) in indicesByNode where indices.count > 1 {
			var wrapperFieldsByLabel = [String: [SeamSignature.Hole.Field]]()
			for index in indices {
				for field in callFills.fills[index].fill.fields where field.deferral == .none && field.property.propertyType.isLazilyInstantiated && !field.property.typeDescription.isOptional {
					wrapperFieldsByLabel[field.property.label, default: []].append(field)
				}
			}
			for (label, wrapperFields) in wrapperFieldsByLabel {
				let instances = Set(wrapperFields.compactMap(\.property.asLazilyInstantiatedInstanceProperty))
				let valuePositions = indices.compactMap { index -> (index: Int, position: Int)? in
					// A fill that takes the wrapper beside the value keeps both forms.
					guard !callFills.fills[index].fill.fields.contains(where: { $0.property.label == label && $0.property.propertyType.isLazilyInstantiated }) else { return nil }
					return callFills.fills[index].fill.fields.firstIndex { $0.property.label == label && $0.deferral == .none && instances.contains($0.property) }.map { (index: index, position: $0) }
				}
				guard !valuePositions.isEmpty, FilledCallRecords.holdsSeamCall(beneath: node, in: world), isLaidOutOnce(node, by: call, in: world) else { continue }
				// The wrapper's own field, of whichever fill declares it first by type: every fill of the node declares the
				// label's wrapper in one type, so which one is read does not follow the fills' order.
				guard Set(wrapperFields.map(\.property)).count == 1,
				      let wrapperField = wrapperFields.min(by: { $0.declaringType.asSource < $1.declaringType.asSource }),
				      wrapperField.property.propertyType == .sendableLazilyInstantiated || !world.isBuiltInsideSendableFunction(call)
				else { return nil }
				for (index, position) in valuePositions {
					callFills.fills[index].fill.fields[position] = wrapperField
				}
			}
		}
		return callFills
	}

	/// Whether some variant of `call` reaches one variant of `node`, its fill node, from two of its fill edges: the cases those
	/// edges carry are laid out as that one variant (`FilledCallRecords`).
	private static func isLaidOutOnce(_ node: DeclarationID, by call: DeclarationID, in world: TypeFactsGraph) -> Bool {
		GenerationWork.record(world.variantCount, by: .countingRoutesOfDeclarations)
		let edges = world.edges(from: call)
		for variant in 0..<Int32(world.variantCount) where world.declaration(of: variant) == call {
			var reached = Set<VariantID>()
			for (offset, callee) in world.calls(of: variant).enumerated() where edges[edges.startIndex + offset] == node {
				guard reached.insert(callee).inserted else { return true }
			}
		}
		return false
	}

	/// Why node records leave the fills of `call`, handed a memo they do not model, to the tree: for a finding, where the
	/// world answers one beneath the call (`FillFindingsFromFacts.answer(in:beneath:callerModule:compilesGeneratedMocks:)`),
	/// as the tree's check reports it in a build that compiles the generated mocks, so that the world reports it in place of
	/// the tree (`NodeRecordRefusal.fillFinding`); otherwise for the memo. A fill whose tree reads a `Sendable` wrapper
	/// beside a plain memo a route hands it is most often such a finding (`sendableWrapperReadBesidePlainMemo`,
	/// `declarationHiddenByField`, a deferring seam's two forms). A call inside a fill is answered from the outermost call
	/// enclosing it, whose keys its findings read, as `FillFindingFacts.refuses(_:call:in:routes:)` answers it.
	private static func refusal(ofHandedMemoBeneath call: DeclarationID, in world: TypeFactsGraph) -> NodeRecordRefusal {
		let root = world.scope(of: world.rootDeclaration).instantiable
		let callerModule = ModuleIdentity(moduleName: root.moduleName, packageName: root.packageName)
		let answeredCall = FillInnerScopes.isInsideFill(call, in: world) ? EnclosingFilledCalls.calls(enclosing: call, in: world).first ?? call : call
		guard case let .findings(findings, work) = FillFindingsFromFacts.answer(in: world, beneath: answeredCall, callerModule: callerModule, compilesGeneratedMocks: true) else { return .fillHandedSendableMemo }
		GenerationWork.record(work, by: .answeringFilledCalls)
		return findings.isEmpty ? .fillHandedSendableMemo : .fillFinding
	}

	/// The labels among `labels` that the tree of the fill whose node is `node` reads inside a `@Sendable` function, beneath no
	/// declaration of the label of its own, as the tree finds them (`ScopeGenerator.labelsReadInsideSendableFunction(among:)`):
	/// a declaration built in a `@Sendable` function of its own opens one for everything beneath it, and a seam call reads
	/// what it passes where the call is, and a parameter it takes `@Sendable` inside a `@Sendable` autoclosure. `nil` where
	/// the tree reads one of `labels`, inside a `@Sendable` function or beneath a seam call that fills a place, as an alias
	/// or as another seam call's parameter that seam does not take `@Sendable`: the world binds the memo there, where the
	/// tree binds the value. Empty where it reads one so as a wrapper's receive, or beneath a seam call that fills a place,
	/// whose fill's own function may be `@Sendable` for reasons the walk does not see
	/// (`ScopeGenerator.buildsInSendableFunction(ofFill:)`): the fill binds every memo as the memo, which the 2.4.5
	/// comparison of the fills that read a label so finds equal.
	private static func labelsReadInsideSendableFunction(beneath node: DeclarationID, among labels: Set<String>, in world: TypeFactsGraph) -> Set<String>? {
		struct Visit: Hashable {
			let declaration: DeclarationID
			let insideSendable: Bool
			/// Beneath a seam call that fills a place, whose fills' functions may be `@Sendable` for reasons this walk does
			/// not see (`ScopeGenerator.buildsInSendableFunction(ofFill:)`).
			let beneathFillingCall: Bool
			let declaredLabels: Set<String>
		}
		var labelsRead = Set<String>()
		// The labels read inside a `@Sendable` function the walk sees, which a memo the fill binds cannot serve: a function that
		// captures a `LazilyInstantiated` is not `@Sendable`.
		var labelsReadInsideSendable = Set<String>()
		// Set where a read is a wrapper's receive or beneath a seam call that fills a place; the walk goes on, for an alias
		// or a seam call's parameter beneath that keeps the tree.
		var bindsEveryMemoAsTheMemo = false
		// The labels read as a wrapper, which a value the fill binds cannot serve.
		var labelsReadAsWrapper = Set<String>()
		// The labels a rename, or a seam call's parameter the seam does not take `@Sendable`, reads inside a `@Sendable`
		// function, where it reads the value the fill binds of it.
		var labelsOfValuesReadInsideSendable = Set<String>()
		var visits = Set<Visit>()
		var pending = [Visit(declaration: node, insideSendable: NodeRecords.buildsInSendableFunction(node, in: world), beneathFillingCall: false, declaredLabels: [])]
		while let visit = pending.popLast() {
			guard visits.insert(visit).inserted else { continue }
			let (declaration, insideSendable, beneathFillingCall, declaredLabels) = (visit.declaration, visit.insideSendable, visit.beneathFillingCall, visit.declaredLabels)
			let scope = world.scope(of: declaration)
			let fillsAPlace = scope.holeArguments.contains(where: { argument in
				switch argument {
				case .fill: true
				case .passUp: false
				}
			})
			var readsInAnotherForm = false
			func recordRead(of label: String, insideSendable: Bool, isValueUnderOwnLabel: Bool, readsWrapper: Bool, readsValueInsideSendable: Bool) {
				guard insideSendable || beneathFillingCall, labels.contains(label), !declaredLabels.contains(label) else { return }
				labelsRead.insert(label)
				if insideSendable {
					labelsReadInsideSendable.insert(label)
				}
				if readsWrapper {
					labelsReadAsWrapper.insert(label)
				}
				if readsValueInsideSendable {
					labelsOfValuesReadInsideSendable.insert(label)
				}
				// Beneath a call that fills a place, the walk cannot tell whether a read outside every `@Sendable` function it
				// sees is inside one.
				readsInAnotherForm = readsInAnotherForm || !isValueUnderOwnLabel || beneathFillingCall && !insideSendable
			}
			for parameter in scope.seamCall?.parameters ?? [] {
				// A deferred parameter read inside a `@Sendable` function, or its own `@Sendable` autoclosure: the call reads the
				// value, which the fill binds by value, as the tree's does; the call reads that binding
				// (`FillCallerSources.fillBinding(ofLabel:fill:)`).
				let readsValue = parameter.deferral == .deferred(isSendable: true) || insideSendable && parameter.deferral == .deferred(isSendable: false)
				// A parameter taken as spelled, read inside a `@Sendable` function: the world does not hand the call the fill’s memo there.
				guard !(insideSendable && !readsValue && labels.contains(parameter.property.label) && !declaredLabels.contains(parameter.property.label)) else { return nil }
				// A call reads the memo's value, which a value the fill binds serves too, as the tree's call reads it.
				recordRead(of: parameter.property.label, insideSendable: readsValue || insideSendable, isValueUnderOwnLabel: readsValue, readsWrapper: false, readsValueInsideSendable: insideSendable && readsValue)
			}
			let declaredHere = Set(NodeRecords.labelsDeclared(by: declaration, in: world))
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case .received:
					recordRead(of: dependency.property.label, insideSendable: insideSendable, isValueUnderOwnLabel: dependency.property.propertyType.isConstant, readsWrapper: !dependency.property.propertyType.isConstant, readsValueInsideSendable: false)
				case let .aliased(fulfillingProperty, _, _):
					// An alias that keeps its fulfilling property's label is not in scope where that property is read.
					if fulfillingProperty.label == dependency.property.label || !declaredHere.contains(fulfillingProperty.label) {
						// Beneath a call that fills a place, the world binds the memo for an alias, where the tree binds the value.
						guard !(beneathFillingCall && labels.contains(fulfillingProperty.label) && !declaredLabels.contains(fulfillingProperty.label)) else { return nil }
						// Inside a `@Sendable` function, the alias reads the value the fill binds, as the tree's does
						// (`FillCallerSources.fillBinding(ofLabel:above:)`).
						recordRead(of: fulfillingProperty.label, insideSendable: insideSendable, isValueUnderOwnLabel: true, readsWrapper: false, readsValueInsideSendable: insideSendable)
					}
				case .instantiated, .forwarded:
					continue
				}
			}
			bindsEveryMemoAsTheMemo = bindsEveryMemoAsTheMemo || readsInAnotherForm
			for child in world.edges(from: declaration) {
				// Only the labels the child reads matter beneath it.
				pending.append(Visit(declaration: child, insideSendable: insideSendable || NodeRecords.buildsInSendableFunction(child, in: world), beneathFillingCall: beneathFillingCall || fillsAPlace, declaredLabels: declaredLabels.union(declaredHere).intersection(labels)))
			}
		}
		// A label read both as its wrapper and as its value inside a `@Sendable` function, which neither binding serves.
		guard labelsReadAsWrapper.isDisjoint(with: labelsOfValuesReadInsideSendable) else { return nil }
		// Where the walk cannot tell every read apart, a label read inside a `@Sendable` function it sees, and never as its
		// wrapper, is still bound by value, as the tree binds it: the memo would be captured there (graph fuzzer seed 4686).
		// The reads it cannot see beneath a call that fills a place read that value too. Every other label keeps its memo.
		return bindsEveryMemoAsTheMemo ? labelsReadInsideSendable.subtracting(labelsReadAsWrapper) : labelsRead
	}

	/// The `Sendable` wrappers the tree of the fill whose node is `node` receives of `labels`, the labels some route hands a
	/// fill of the call a memo of, which the fill reads as the `@Sendable` memo it takes of the label where the wrapper is
	/// that memo's (`ScopeGenerator.FillDispatcher.sendableWrapperReads(ofLabelsHandedAsMemo:labelsReadOnlyAsPlaceField:among:)`).
	private static func sendableWrapperReads(beneath node: DeclarationID, ofLabels labels: Set<String>, in world: TypeFactsGraph) -> Set<Property> {
		var sendableWrapperReads = Set<Property>()
		var pending = [node]
		var visited: Set = [node]
		while let declaration = pending.popLast() {
			for dependency in world.scope(of: declaration).instantiable.dependencies {
				let read: Property? = switch dependency.source {
				case .received:
					dependency.property
				case let .aliased(fulfillingProperty, _, _):
					fulfillingProperty
				case .instantiated, .forwarded:
					nil
				}
				if let read, labels.contains(read.label), read.propertyType.isSendable {
					sendableWrapperReads.insert(read)
				}
			}
			for child in world.edges(from: declaration) where visited.insert(child).inserted {
				pending.append(child)
			}
		}
		return sendableWrapperReads
	}

	/// Whether the fill whose node is `node` is handed the structs of its own level (`ScopeGenerator.readsFillInnerScopes`):
	/// it builds its type in no `@Sendable` builder function of the type's own, and its tree holds a call that re-enters a
	/// fill of `keysDeclaredAbove`, whose case's member is called on the struct, or, where `readsCallingTreesLevels`, a site
	/// of the calling tree's holes or a call that passes a place up.
	private static func readsInnerScopes(_ node: DeclarationID, in world: TypeFactsGraph, readsCallingTreesLevels: Bool, keysDeclaredAbove: Set<String>) -> Bool {
		guard world.property(of: node)?.propertyType.isSendable != true else { return false }
		// Each declaration with the keys of the fills the calls above it declare, the fill's own call's and those of the calls
		// between: a call beneath the fill re-enters a fill a call inside the fill declares too, as the tree's
		// `holdsCallReenteringEnclosingFill` holds of it. A declaration is visited again where it is met beneath a key it was
		// not met beneath before, as a fill's tree that calls its seam again meets its own declarations beneath that call.
		var pending = [(declaration: node, keysAbove: keysDeclaredAbove)]
		var keysVisitedBeneath: [DeclarationID: Set<String>] = [node: keysDeclaredAbove]
		while let (declaration, keysAbove) = pending.popLast() {
			if readsCallingTreesLevels, world.kind(of: declaration) == .hole {
				return true
			}
			var passesUpAPlace = false
			var reentersFill = false
			var keysBeneath = keysAbove
			for argument in world.scope(of: declaration).holeArguments {
				switch argument {
				case .passUp:
					passesUpAPlace = true
				case let .fill(hole, _, _):
					reentersFill = reentersFill || keysAbove.contains(ScopeGenerator.fillKey(of: hole))
					keysBeneath.insert(ScopeGenerator.fillKey(of: hole))
				}
			}
			// The fill's node counts too: a node that calls a seam is claimed as that call (`NodeRecords.callsSeam(_:in:)`), as the
			// tree's `passesUpBuilder` and `holdsCallReenteringEnclosingFill` hold of the fill's own scope.
			guard !(readsCallingTreesLevels && passesUpAPlace || reentersFill) else { return true }
			for child in world.edges(from: declaration) where !(keysVisitedBeneath[child]?.isSuperset(of: keysBeneath) ?? false) {
				// A child first met shares the keys above it rather than copying them: only a call beneath it, which declares
				// a key of its own, copies them, so a walk grows with the calls times their keys, never the nodes times them.
				let keys = keysVisitedBeneath[child].map { $0.union(keysBeneath) } ?? keysBeneath
				keysVisitedBeneath[child] = keys
				pending.append((child, keys))
			}
		}
		return false
	}

	/// Whether `declaration` is a site of the calling tree's holes, or a call that passes a place up.
	static func isPlace(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		world.kind(of: declaration) == .hole || world.scope(of: declaration).holeArguments.contains { argument in
			switch argument {
			case .passUp: true
			case .fill: false
			}
		}
	}

	/// The labels of the places that fills of calls inside the tree of `node`, a fill's node, build, which no other node
	/// beneath `node` reads. Such a fill reads its place's label as its caller's (`TypeFactsGraph`'s fill reads), which
	/// reaches `node` through the call.
	private static func labelsBuiltByFills(beneath node: DeclarationID, in world: TypeFactsGraph) -> Set<String> {
		var visited: Set<DeclarationID> = [node]
		var pending = Array(world.edges(from: node))
		var fillsByLabel = [String: [DeclarationID]]()
		// The nodes beneath `node` that read each label's value, found in the same walk: read again for each label, every node
		// beneath a fill whose tree nests calls k deep was read for each of the labels of the fills beneath it.
		var readersByLabel = [String: Set<DeclarationID>]()
		while let declaration = pending.popLast() {
			guard visited.insert(declaration).inserted else { continue }
			if world.construction(of: declaration) == .fill, let label = world.property(of: declaration)?.label {
				fillsByLabel[label, default: []].append(declaration)
			}
			for readID in world.reads(of: declaration) where world.read(readID).channel == .value {
				readersByLabel[world.text(ofLabel: world.read(readID).label), default: []].insert(declaration)
			}
			pending.append(contentsOf: world.edges(from: declaration))
		}
		var labelsBuilt = Set<String>()
		for (label, fills) in fillsByLabel {
			// The fills and the nodes between them and `node` read the label through the fills; the walk up from the fills
			// stops once every other reader of the label is among them.
			var readersElsewhere = readersByLabel[label, default: []].subtracting(fills)
			// A node beneath a fill of the label reads the label only where a cycle leads back through `node` to a call that
			// builds the place again, which the tree closes by reusing that call's fill by name: such a read is the fill's.
			var downward = fills
			var beneathFills = Set(fills)
			while !readersElsewhere.isEmpty, let declaration = downward.popLast() {
				for child in world.edges(from: declaration) where child != node && visited.contains(child) && beneathFills.insert(child).inserted {
					readersElsewhere.remove(child)
					downward.append(child)
				}
			}
			var throughFills = Set(fills)
			var upward = fills
			while !readersElsewhere.isEmpty, let declaration = upward.popLast() {
				for parent in world.parents(of: declaration).map(\.parent) where parent != node && visited.contains(parent) && throughFills.insert(parent).inserted {
					readersElsewhere.remove(parent)
					upward.append(parent)
				}
			}
			guard readersElsewhere.isEmpty else { continue }
			labelsBuilt.insert(label)
		}
		return labelsBuilt
	}

	/// The labels `node`, the node of a fill of `call` on a cycle, reads from above only through another fill of `call`: a
	/// call inside the fill's tree that builds `call`'s seam again (an edge back to `call`, or to one of its fills) passes
	/// it `call`'s fills by name, and each reads what it reads where it is declared, so `node` reads none of another fill's
	/// reads. A world's reads from above join every read of the cycle, so a declaration beneath `node` counts as reading a
	/// label itself where no edge from it leads to a reader of the label, and its parents beneath `node` that read the
	/// label read it through it.
	private static func labelsReadOnlyThroughOtherFills(of call: DeclarationID, by node: DeclarationID, in world: TypeFactsGraph) -> Set<String> {
		let otherFills = world.edges(from: call).filter { $0 != node && world.construction(of: $0) == .fill }
		guard !otherFills.isEmpty else { return [] }
		var backTargets = Set(otherFills)
		backTargets.insert(call)
		var beneath = [DeclarationID]()
		var visited: Set = [node]
		var pending = [node]
		while let declaration = pending.popLast() {
			beneath.append(declaration)
			for child in world.edges(from: declaration) where !backTargets.contains(child) && visited.insert(child).inserted {
				pending.append(child)
			}
		}
		var labels = Set<String>()
		for readID in world.reads(of: node) {
			let label = world.read(readID).label
			func readsLabel(_ declaration: DeclarationID) -> Bool {
				world.reads(of: declaration).contains { world.read($0).label == label }
			}
			// An edge back to `call` leads to every fill of it, `node` among them, whose own reads are counted where it is.
			let otherFillsRead = otherFills.contains(where: readsLabel)
			let callReceivesLabel = receivesItself(call, label: world.text(ofLabel: label), in: world)
			var reaching = Set<DeclarationID>()
			for declaration in beneath where readsLabel(declaration) {
				let edges = world.edges(from: declaration)
				let readThroughEdgeBack = edges.contains { $0 == call ? otherFillsRead : backTargets.contains($0) && readsLabel($0) }
				let readThroughEdgeForward = edges.contains { !backTargets.contains($0) && readsLabel($0) }
				// A call made again is handed what the seam receives itself where it is made, whatever its fills read.
				let makesCallReceivingLabel = callReceivesLabel && edges.contains(call)
				if receivesItself(declaration, label: world.text(ofLabel: label), in: world) || makesCallReceivingLabel || (!readThroughEdgeBack && !readThroughEdgeForward) {
					reaching.insert(declaration)
				}
			}
			var upward = Array(reaching)
			while !reaching.contains(node), let declaration = upward.popLast() {
				for parent in world.parents(of: declaration).map(\.parent) where visited.contains(parent) && readsLabel(parent) && reaching.insert(parent).inserted {
					upward.append(parent)
				}
			}
			if !reaching.contains(node) {
				labels.insert(world.text(ofLabel: label))
			}
		}
		return labels
	}

	/// Whether the type `declaration` builds receives `label` itself, required or only if available, directly or through an
	/// alias of a property it does not declare: a read of its own, whatever its edges also lead to a reader of the label.
	private static func receivesItself(_ declaration: DeclarationID, label: String, in world: TypeFactsGraph) -> Bool {
		let dependencies = world.scope(of: declaration).instantiable.dependencies
		let declaredLabels = Set(dependencies.compactMap { dependency -> String? in
			switch dependency.source {
			case .instantiated, .forwarded:
				dependency.property.label
			case .received, .aliased:
				nil
			}
		})
		return dependencies.contains { dependency in
			switch dependency.source {
			case .received:
				dependency.property.label == label
			case let .aliased(fulfillingProperty, _, _):
				fulfillingProperty.label == label && !declaredLabels.contains(label)
			case .instantiated, .forwarded:
				false
			}
		}
	}

	/// The facts of `fill`, a fill `call` passes, whose node is `node`, which is handed the structs of its own level where `readsInnerScopes`, and
	/// whose tree reads `formsRead` where they are known: a field of a label the tree reads is received only where the tree
	/// reads its form. `nil` reads every field of a label the tree reads.
	/// The labels a call of another module's public mock in the tree beneath `node` reads of the scopes above it: those of
	/// the parameters it passes the called mock. A label only the call's own fills read, which a level of the called mock
	/// binds, is handed those fills in their scope, as the tree hands it, so the fill around the call binds no field of it.
	private static func labelsReadByPublicMockCalls(beneath node: DeclarationID, in world: TypeFactsGraph) -> Set<String> {
		var labels = Set<String>()
		var visited: Set = [node]
		var pending = Array(world.edges(from: node))
		while let declaration = pending.popLast() {
			guard visited.insert(declaration).inserted else { continue }
			if world.construction(of: declaration) == .publicMockCall, let call = world.scope(of: declaration).publicMockCall {
				let passedLabels = Set(call.passedParameters.map(\.dependency.property.label))
				for readID in world.reads(of: declaration) where (world.read(readID).channel == .value || world.read(readID).channel == .optionalValue) && passedLabels.contains(world.text(ofLabel: world.read(readID).label)) {
					labels.insert(world.text(ofLabel: world.read(readID).label))
				}
			}
			pending.append(contentsOf: world.edges(from: declaration))
		}
		return labels
	}

	/// The labels only the calls of other modules' public mocks at or beneath `node` receive, where each such call omits
	/// the label on the tier it reaches (`PublicMockCall.omittedParameters`): every reader passes `nil`, so the tree reads
	/// nothing of the label above it, as the walk's call passes nothing for it. A label any other scope beneath receives, or
	/// a call's fill is handed, is read.
	static func labelsOmittedByEveryPublicMockCall(atOrBeneath node: DeclarationID, in world: TypeFactsGraph) -> Set<String> {
		var omitted = Set<String>()
		var read = Set<String>()
		var visited = Set<DeclarationID>()
		var pending = [node]
		while let declaration = pending.popLast() {
			guard visited.insert(declaration).inserted else { continue }
			let scope = world.scope(of: declaration)
			var omittedByCall = Set<String>()
			if let call = scope.publicMockCall {
				for parameter in call.omittedParameters {
					if case let .received(property, _) = parameter.role {
						omittedByCall.insert(property.label)
					}
				}
				omitted.formUnion(omittedByCall)
			}
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					break
				case .received:
					if !omittedByCall.contains(dependency.property.label) {
						read.insert(dependency.property.label)
					}
				case let .aliased(fulfillingProperty, _, _):
					read.insert(fulfillingProperty.label)
				}
			}
			for properties in scope.fillReceivedProperties.values {
				read.formUnion(properties.map(\.label))
			}
			pending.append(contentsOf: world.edges(from: declaration))
		}
		return omitted.subtracting(read)
	}

	/// The labels a hand-written mock that builds `node` or a node of the tree beneath it in a mock root's world passes the
	/// value of its own name (`NodeRecords.argumentsPassedTheirOwnName(of:given:)`), as the walk does: each argument without a
	/// default no dependency of its type is passed to, which only an `#if` clause the build does not select declares, in a
	/// build that compiles no generated mock. The fill reads each from the scopes above it.
	private static func labelsPassedTheirOwnName(beneath node: DeclarationID, in world: TypeFactsGraph) -> Set<String> {
		guard world.isMockWorld else { return [] }
		var labels = Set<String>()
		var visited: Set = [node]
		var pending = [node]
		while let declaration = pending.popLast() {
			let scope = world.scope(of: declaration)
			if let mock = NodeRecords.fillTreeHandWrittenMock(of: declaration, in: world) {
				for (_, argument) in NodeRecords.argumentsPassedTheirOwnName(of: mock.function, given: scope.instantiable.dependencies) {
					labels.insert(argument.innerLabel)
				}
			}
			// A call of another module's public mock passes each builder it passes up under the label its leaf receives it as,
			// which `mock()` takes (`MockRootNames.passedUpBuilderName(of:)`).
			if let call = scope.publicMockCall {
				for dependency in scope.instantiable.dependencies where call.passesUpBuilder(receivedAs: dependency.property) {
					labels.insert(dependency.property.label)
				}
			}
			for target in world.edges(from: declaration) where visited.insert(target).inserted {
				pending.append(target)
			}
		}
		return labels
	}

	/// The labels of `fill`'s deferred parameters' fields its tree reads (`readLabels`) beneath whose declaration a call inside
	/// any fill of `call`, the fill's own or another's, builds the seam of `call` again, which the fill binds from its struct:
	/// the fill, one function, would read the caller's declaration where the call inside hands its own. 2.4.6's tree walks
	/// every fill of the call alike.
	static func deferredLabelsHiddenByReenteringCalls(of fill: ScopeGeneratorUnderConstruction.Fill, readLabels: Set<String>, call: DeclarationID, in world: TypeFactsGraph) -> Set<String> {
		Set(fill.fields.filter { $0.isDeferredParameter && readLabels.contains($0.property.label) }.map(\.property.label).filter { label in
			FilledCallRecords.callsItsSeamAgainBeneathDeclaration(of: [label], inTreeOf: call, call: call, in: world, reenteringCalls: [])
		})
	}

	private static func facts(of fill: ScopeGeneratorUnderConstruction.Fill, node: DeclarationID, call: DeclarationID, readingForms formsRead: Set<Property>?, in world: TypeFactsGraph, readsInnerScopes: Bool, labelsBoundByValue: Set<String>, labelsHandedToReenteredFunctions: Set<String>) -> FillFacts {
		// What the fill's tree reads from above it, by label: required where a read asks for the label's value.
		var readLabels = Set<String>()
		var requiredLabels = Set<String>()
		// By label the tree reads only if available, the forms it reads it in (`Read.form`), which only a production world knows.
		var formsReadByLabel = [String: Set<Property>]()
		// The fill's node is the declaration of the property it fills, built as the fill builds it.
		let filledProperty = world.property(of: node)
		let labelsBuiltBeneath = labelsBuiltByFills(beneath: node, in: world)
		let labelsReadOnlyByOtherFills = world.isOnCycle(call) ? labelsReadOnlyThroughOtherFills(of: call, by: node, in: world) : []
		// A label only calls beneath omit is read by nothing: each call passes `nil` for it.
		let labelsOmittedByEveryCall = world.receives.publicMockCallRows != nil ? labelsOmittedByEveryPublicMockCall(atOrBeneath: node, in: world) : []
		for readID in world.reads(of: node) where !labelsReadOnlyByOtherFills.contains(world.text(ofLabel: world.read(readID).label)) && !labelsOmittedByEveryCall.contains(world.text(ofLabel: world.read(readID).label)) {
			let read = world.read(readID)
			// A fill of a call inside the fill's tree builds its place's property as the node does, so its read of that label
			// is no read of the caller's, even where a child of that fill receives the label only if available.
			if read.channel == .value, labelsBuiltBeneath.contains(world.text(ofLabel: read.label)) {
				continue
			}
			// The node's own label is the fill's to build: a child closing a cycle on it reads the node, and only a receive of
			// it only if available beneath reads the caller's, never required.
			if read.channel == .value, world.text(ofLabel: read.label) == filledProperty?.label {
				if world.edges(from: node).contains(where: { child in
					world.reads(of: child).contains { world.read($0) == Read(.optional, label: read.label) }
				}) {
					readLabels.insert(world.text(ofLabel: read.label))
				}
				continue
			}
			switch read.channel {
			case .value:
				readLabels.insert(world.text(ofLabel: read.label))
				requiredLabels.insert(world.text(ofLabel: read.label))
			case .optional, .optionalValue, .fill:
				readLabels.insert(world.text(ofLabel: read.label))
				if let form = world.formProperty(read.form) {
					formsReadByLabel[world.text(ofLabel: read.label), default: []].insert(form)
				}
			case .alias, .madeAgain, .mock, .carrier, .family, .override, .inlinePlaceBuilder:
				break
			}
		}
		let labelsPassedTheirOwnName = labelsPassedTheirOwnName(beneath: node, in: world)
		readLabels.formUnion(labelsPassedTheirOwnName)
		// A deferred parameter's field whose label the fill's tree reads, where a call inside the tree builds the call's seam again
		// beneath another declaration of it, is bound from the struct at the fill's top: the fill, one function, would read the
		// caller's declaration for both calls, while the call inside hands its own (`fillDeferredLabelsHiddenByReenteringCalls`).
		let deferredLabelsBoundFromStruct = deferredLabelsHiddenByReenteringCalls(of: fill, readLabels: readLabels, call: call, in: world)
		let (boundFill, _) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil, deferredLabelsBoundFromStruct: deferredLabelsBoundFromStruct, deferredLabelsBoundByValue: labelsBoundByValue)
		// What the fill's tree receives from above it of the labels of the fields it binds, in the forms it reads them.
		let formsReceived = Set(receivedForms(beneath: node, ofLabels: Set(boundFill.fields.map(\.property.label)), in: world))
		// A memo's field whose label the tree reads only as a wrapper the field does not give, the caller's, is no read of the
		// field, as the tree's fill finds (`FillFacts.readsCallersFormOfHandedLabel`): of a `LazilyInstantiated` memo, a tree
		// that reads no `LazilyInstantiated` of its label.
		let memoFieldsNotRead = Set(boundFill.fields.filter { field in
			field.isDeferredParameter && !FillTreeReadFacts.reads(field.property, among: formsReceived)
				&& (field.deferral == .deferred(isSendable: true) || !formsReceived.contains { $0.propertyType == .lazilyInstantiated && $0.asLazilyInstantiatedInstanceProperty?.asUnwrappedProperty == field.property.asUnwrappedProperty })
		}.map(\.property))
		// A call of a public mock inside the fill's tree hands the called mock the value of each label it reads in the form the
		// field gives it, which the forms the fill's own tree receives (`formsRead`) leave out.
		let labelsReadByPublicMockCalls = labelsReadByPublicMockCalls(beneath: node, in: world)
		// The tree reads such a label in the caller's form, which the fill takes from the caller where a route to its case holds
		// no level of the label (`ScopeGeneratorUnderConstruction.callerReads(of:child:labelsHandedToReenteredFunctions:log:)`).
		let labelsReadInCallersForm = Set(memoFieldsNotRead.map(\.label))
		// A field whose label the tree reads only if available, in none of the forms the field gives, is read by nothing: each
		// such read is `nil`, and a variable the fill bound for it would be one Swift warns is never used.
		let labelsOfFieldsReadInNoForm = Set(boundFill.fields.map(\.property).filter { field in
			guard !requiredLabels.contains(field.label), let forms = formsReadByLabel[field.label] else { return false }
			return !FillTreeReadFacts.reads(field, among: forms)
				&& field.asLazilyInstantiatedInstanceProperty.map { forms.contains($0.asUnwrappedProperty) } != true
		}.map(\.label))
		let received = Set(boundFill.fields.map(\.property).filter { field in
			readLabels.contains(field.label) && !labelsOfFieldsReadInNoForm.contains(field.label) && (labelsReadByPublicMockCalls.contains(field.label) || formsRead.map { FillTreeReadFacts.reads(field, among: $0) } != false) && !memoFieldsNotRead.contains(field)
		}).union(formsReceived.filter { labelsReadInCallersForm.contains($0.label) })
		// A field the fill declares of a label its tree reads only if available, in none of the field's forms, hides the
		// caller's declaration there, as the fill's generator declares every field it binds, so the read sees the field, in no
		// form it reads: a level of the called mock, not its root, binds the label again in another form (`mockBindsAgain`),
		// which inline's read sees too. A required read looks past the field for a declaration of its own form, the caller's,
		// as inline's does. A call inside the fill's tree reads it in the field's form, and a root's field is the caller's own
		// value.
		let labelsHiddenByFieldsOfOtherForms = Set(boundFill.fields.filter { field in
			formsRead != nil && readLabels.contains(field.property.label) && !requiredLabels.contains(field.property.label) && !field.isBoundByPublicMockRoot
				&& !labelsReadByPublicMockCalls.contains(field.property.label) && !received.contains { $0.label == field.property.label }
		}.map(\.property.label)).union(labelsOfFieldsReadInNoForm)
		let treeReads = FillTreeReadFacts(
			received: received,
			required: received.filter { requiredLabels.contains($0.label) },
			readsInnerScopes: readsInnerScopes,
			fieldsCarriedBySites: [],
		)
		let callerReads = ScopeGeneratorUnderConstruction.callerReads(of: boundFill, child: treeReads, labelsHandedToReenteredFunctions: labelsHandedToReenteredFunctions)
		var parametersTaken = [SeamSignature.Hole.Field]()
		var payloadFields = [SeamSignature.Hole.Field]()
		if let selection = ScopeGenerator.FillFieldSelection(hole: boundFill.hole, boundLabels: boundFill.boundLabels, fields: boundFill.fields, treeReads: treeReads) {
			payloadFields = selection.payloadFieldIndices.map { boundFill.fields[$0] }
			for index in selection.parameterFieldIndices {
				let field = boundFill.fields[index]
				parametersTaken.append(callerReads.parameterByLabel[field.property.label] ?? field)
			}
		}
		parametersTaken.append(contentsOf: callerReads.innerScopeParameters)
		let filledScope = world.scope(of: node)
		let declaresFunction = filledProperty?.propertyType.isConstant == false
			|| !filledScope.propertiesToGenerate.isEmpty
			|| filledScope.seamCall != nil
			|| filledScope.publicMockCall != nil
			// The builder function of a type that binds a place of an internal mock's fill from its builder (`FillPlace`).
			|| filledScope.instantiatedDependenciesNotGenerated.contains { NodeRecords.placeBuilderBinding(of: $0.property, at: node, in: world) != nil }
		var facts = FillFacts(
			key: fill.key,
			declaration: node,
			functionNameStem: fill.functionNameStem,
			hole: boundFill.hole,
			carrierUse: fill.carrierUse,
			takesPayloadFields: fill.returnsWrapperBuilder,
			boundLabels: boundFill.fields.map(\.property.label).filter(boundFill.boundLabels.contains),
			bound: boundFill.fields.filter { boundFill.boundLabels.contains($0.property.label) && treeReads.reads($0.property) }.map(\.property.label),
			memoBoundLabels: Set(boundFill.fields.filter(\.bindsMemo).map(\.property.label)),
			parametersTaken: parametersTaken,
			memberParameters: (fill.returnsWrapperBuilder ? payloadFields : []) + parametersTaken,
			payloadFields: payloadFields,
			callerReads: callerReads.parameterByLabel.keys.sorted().map { CallerRead(label: $0, isRequired: requiredLabels.contains($0) || labelsHandedToReenteredFunctions.contains($0)) },
			parametersTakenOfCallerReads: callerReads.parameterByLabel.sorted { $0.key < $1.key }.map(\.value.property),
			readLabels: readLabels.sorted(),
			labelsReadOrDeclared: Set(boundFill.fields.map(\.property.label)).union(readLabels).sorted(),
			declaresFunction: declaresFunction,
			returnsBoundValue: filledProperty?.propertyType.isConstant ?? false,
			readsInnerScopes: treeReads.readsInnerScopes,
			innerScopeParameters: callerReads.innerScopeParameters,
		)
		let irreconcilableFields = ScopeGenerator.irreconcilableFields(of: fill.caseHoles)
		facts.irreconcilableLabels = Set(irreconcilableFields.keys)
		facts.placesComeFromBothRootEnums = fill.hole.enumPlace != nil && Set(fill.caseHoles.map { SeamSignature.ScopeEnum.rootKey(of: $0).isSendable }).count > 1
		facts.labelsHiddenByFieldsOfOtherForms = labelsHiddenByFieldsOfOtherForms
		facts.labelsPassedTheirOwnName = labelsPassedTheirOwnName
		let labelsDeclaredOutOfReach = Set(fill.caseHoles.flatMap { hole in
			hole.uncarriedDeclarations.map(\.property.label) + hole.cycleReentryDeclarations.map(\.property.label) + hole.declarationsHiddenByFields.map(\.property.label)
		})
		facts.labelsDeclaredOutOfReachAtPlaces = labelsDeclaredOutOfReach
		facts.sendableMemoBoundLabels = Set(boundFill.fields.filter { $0.bindsMemo && $0.deferral == .deferred(isSendable: true) }.map(\.property.label))
		facts.readsCallersFormOfHandedLabel = readsCallersFormOfHandedLabel(formsReceived, handedFields: boundFill.fields.filter { boundFill.boundLabels.contains($0.property.label) } + facts.memberParameters)
		facts.deferredLabelsHiddenByReenteringCalls = deferredLabelsBoundFromStruct
		return facts
	}

	/// The forms of `labels` the tree beneath `node`, a fill's, receives from above it: a receive beneath a declaration of the
	/// label in the fill's tree reads that declaration.
	private static func receivedForms(beneath node: DeclarationID, ofLabels labels: Set<String>, in world: TypeFactsGraph) -> [Property] {
		guard !labels.isEmpty else { return [] }
		var forms = [Property]()
		var pending = [(declaration: node, declaredLabels: Set<String>())]
		var visited = Set<DeclarationID>()
		while let (declaration, declaredLabels) = pending.popLast() {
			guard visited.insert(declaration).inserted else { continue }
			for dependency in world.scope(of: declaration).instantiable.dependencies {
				let received: Property? = switch dependency.source {
				case .received:
					dependency.property
				case let .aliased(fulfillingProperty, _, _):
					fulfillingProperty
				case .instantiated, .forwarded:
					nil
				}
				if let received, labels.contains(received.label), !declaredLabels.contains(received.label) {
					forms.append(received)
				}
			}
			let childDeclaredLabels = declaredLabels.union(NodeRecords.labelsDeclared(by: declaration, in: world)).intersection(labels)
			for child in world.edges(from: declaration) {
				pending.append((declaration: child, declaredLabels: childDeclaredLabels))
			}
		}
		return forms
	}

	/// Whether `forms`, what a fill's tree receives from above it, hold a form of a label of `handedFields` that none of
	/// them gives, nor a memo the fill binds that serves it, as the tree's fill finds
	/// (`ScopeGenerator.receivesOnlyWhatItIsHanded(handedParameterFields:)`).
	private static func readsCallersFormOfHandedLabel(_ forms: Set<Property>, handedFields: [SeamSignature.Hole.Field]) -> Bool {
		let handedLabels = Set(handedFields.map(\.property.label))
		func isHanded(_ received: Property) -> Bool {
			handedFields.contains { field in
				field.property == received
					|| field.property.asOptionalProperty == received
					|| field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding.map { $0 == received || $0.asOptionalProperty == received } == true
			} || servingMemo(of: received)
		}
		// A memo the fill binds of the read's own kind of wrapper, whose value its tree reads too
		// (`ScopeGenerator.fillBoundMemo(servingWrapperRead:)`).
		func servingMemo(of received: Property) -> Bool {
			guard let instance = received.asLazilyInstantiatedInstanceProperty else { return false }
			let deferral = SeamSignature.Parameter.Deferral.deferred(isSendable: received.propertyType == .sendableLazilyInstantiated)
			return handedFields.contains { field in
				field.property.label == received.label
					&& field.bindsMemo
					&& field.deferral == deferral
					&& field.property.asUnwrappedProperty == instance.asUnwrappedProperty
					&& forms.contains(field.property)
			}
		}
		return !forms.filter { handedLabels.contains($0.label) }.allSatisfy { isHanded($0) || isHanded($0.asUnwrappedProperty) }
	}
}

/// What a call hands each read a fill makes of the caller's scope, on one of the call's variants (step 3, row 2): the
/// caller's nearest declaration of the read's label, or `nil` where none answers it. Per variant, since the declarations
/// above a call are the one thing two routes to it can differ in.
struct FillCallerSources {
	/// The sources of `world`'s fills' caller reads, which look each variant's caller up in a map made once.
	/// - Parameter seamTree: What `world`'s root, where it is a seam, is handed (`SeamTree.rootDeclarations`), which answers
	///   a read that reaches the root, as the seam's generated initializer binds each parameter in its body; `nil` for any
	///   other root.
	/// - Parameter makesFactsAhead: Whether the facts of each call whose fills hold a call of a seam or a public mock are made
	///   now, for the climbs from such calls that making records reads. Sources that making a call's facts itself makes,
	///   through the fill findings beneath the call (`FillFindingsFromFacts.Routes`), make none ahead, or they would make
	///   that call's facts again.
	init(world: TypeFactsGraph, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree? = nil, makesFactsAhead: Bool = true) {
		GenerationWork.record(world.variantCount, by: .findingCallersOfVariants)
		self.world = world
		var callerByVariant = [(caller: VariantID, edge: Int)?](repeating: nil, count: world.variantCount)
		var variantsByDeclaration = [DeclarationID: [VariantID]]()
		for caller in 0..<Int32(world.variantCount) {
			variantsByDeclaration[world.declaration(of: caller), default: []].append(caller)
			let calls = world.calls(of: caller)
			for (edge, callee) in calls.enumerated() where callerByVariant[Int(callee)] == nil {
				callerByVariant[Int(callee)] = (caller, edge)
			}
		}
		self.callerByVariant = callerByVariant
		self.variantsByDeclaration = variantsByDeclaration
		ownDeclarations = OwnDeclarations(world: world)
		rootDeclarations = seamTree?.rootDeclarations ?? world.mockRootNames.outerDeclarations
		// Found once for the world, up from each place it holds, rather than down from each fill's node: read for each fill,
		// every node beneath a fill nested k deep was read again at each of the k fills around it.
		var holdsPlace = [Bool](repeating: false, count: world.declarationCount)
		var pending = [DeclarationID]()
		for declaration in 0..<DeclarationID(world.declarationCount) where FillFacts.isPlace(declaration, in: world) {
			holdsPlace[Int(declaration)] = true
			pending.append(declaration)
		}
		while let declaration = pending.popLast() {
			for parent in world.parents(of: declaration).map(\.parent) where !holdsPlace[Int(parent)] {
				holdsPlace[Int(parent)] = true
				pending.append(parent)
			}
		}
		holdsPlaceByDeclaration = holdsPlace
		// The facts of each call whose fills hold a call of a seam or a public mock, made once for the world: the sources of
		// such a call's caller reads climb through every fill above it (`nearestDeclaration(of:above:)`), and made at each
		// climb, the facts of a chain of k calls nested in each other's fills were made k times for each label each call reads.
		var isAboveCall = [Bool](repeating: false, count: world.declarationCount)
		for declaration in 0..<DeclarationID(world.declarationCount) where makesFactsAhead && (world.construction(of: declaration) == .seamCall || world.construction(of: declaration) == .publicMockCall) {
			pending.append(declaration)
		}
		while let declaration = pending.popLast() {
			for parent in world.parents(of: declaration).map(\.parent) where !isAboveCall[Int(parent)] {
				isAboveCall[Int(parent)] = true
				pending.append(parent)
			}
		}
		var factsMadeAhead = [DeclarationID: [FillFacts]?]()
		for fill in 0..<DeclarationID(world.declarationCount) where isAboveCall[Int(fill)] && world.construction(of: fill) == .fill {
			for call in world.parents(of: fill).map(\.parent) where factsMadeAhead[call] == nil {
				// A call whose fills node records refuse has `nil` facts, and binds nothing a climb reads.
				factsMadeAhead.updateValue(Self.factsOfFills(of: call, in: world), forKey: call)
			}
		}
		self.factsMadeAhead = factsMadeAhead
		// One walk per route of the seam's calls, made once for the world, rather than one per fill.
		callRoutesThroughFills = seamTree.map { SeamCallRoutes.callRoutesThroughFills(in: world, seamTree: $0) } ?? [:]
		let variantsAnsweredApart = Self.variantsAnsweredApartByLabel(in: world)
		guard !variantsAnsweredApart.isEmpty else { return }
		var callersByVariant = [[VariantID]](repeating: [], count: world.variantCount)
		for caller in 0..<VariantID(world.variantCount) {
			GenerationWork.record(world.calls(of: caller).count, by: .gatheringCallersOfVariants)
			for callee in world.calls(of: caller) {
				callersByVariant[Int(callee)].append(caller)
			}
		}
		// A label that every route to a call declares is read of the declaration nearest to it, whatever the calls answer.
		for (label, variants) in variantsAnsweredApart {
			for (variant, nearest) in declarationsOnRoutes(of: label, to: variants, callersByVariant: callersByVariant) {
				labelsAnsweredApart[variant, default: []].insert(label)
				nearestDeclarationsOfLabelsAnsweredApart[variant, default: [:]][label] = nearest
			}
		}
	}

	/// The routes of the seam's calls whose paths pass through each fill's node (`SeamCallRoutes.callRoutesThroughFills(in:seamTree:)`);
	/// empty in a world whose root is no seam.
	let callRoutesThroughFills: [DeclarationID: [SeamCallRoutes.RouteThroughFill]]

	/// Whether the tree of `node`, a fill's node, holds a site of the calling tree's holes, or a call that passes a place
	/// up, the node's own included (`ScopeGenerator`'s `containsBuildSite || passesUpBuilder` of a fill), which the code
	/// around the call hands it: such a fill is declared where its call is, never once by the root.
	func holdsPlace(beneath node: DeclarationID) -> Bool {
		holdsPlaceByDeclaration[Int(node)]
	}

	/// The source of each of `facts`' caller reads, in their order, where `call` is reached as `variant`.
	func of(facts: FillFacts, call: DeclarationID, variant: VariantID) -> [ArgumentSource] {
		zip(declarations(facts: facts, call: call, variant: variant), facts.parametersTakenOfCallerReads).map { declared, parameter in
			declared.map { Self.argument(reading: parameter, declaredAs: $0) } ?? .nil
		}
	}

	/// The sources of `facts`' caller reads where a call inside `reenteringFill` re-enters `call`, reached as `variant`
	/// above the fill: a label the fill binds is read of the fill's field, as the walk hands the re-entered level function
	/// the fill's own value, and every other of the caller's declaration (`of(facts:call:variant:)`).
	func of(facts: FillFacts, call: DeclarationID, variant: VariantID, reenteredFrom reenteringFill: VariantID) -> [ArgumentSource] {
		zip(declarations(facts: facts, call: call, variant: variant, reenteredFrom: reenteringFill), facts.parametersTakenOfCallerReads).map { declared, parameter in
			declared.map { Self.argument(reading: parameter, declaredAs: $0) } ?? .nil
		}
	}

	/// The declarations that answer `facts`' caller reads where a call inside `reenteringFill` re-enters `call`
	/// (`of(facts:call:variant:reenteredFrom:)`).
	func declarations(facts: FillFacts, call: DeclarationID, variant: VariantID, reenteredFrom reenteringFill: VariantID) -> [Property?] {
		zip(facts.callerReads, declarations(facts: facts, call: call, variant: variant)).map { callerRead, declared in
			fillBinding(ofLabel: callerRead.label, fill: reenteringFill) ?? declared
		}
	}

	/// The caller's declaration that answers each of `facts`' caller reads, in their order, where `call` is reached as
	/// `variant`, or `nil` where none does.
	func declarations(facts: FillFacts, call: DeclarationID, variant: VariantID) -> [Property?] {
		let edges = world.edges(from: call)
		let reads = Array(world.reads(of: facts.declaration))
		guard let edge = edges.firstIndex(of: facts.declaration) else { return facts.callerReads.map { _ in nil } }
		let sources = Array(world.sources(ofCall: edge - edges.startIndex, of: variant))
		return facts.callerReads.map { callerRead in
			// The read of the label's value, else its read only if available.
			let readIndex = reads.indices.first { world.read(reads[$0]).channel == .value && world.text(ofLabel: world.read(reads[$0]).label) == callerRead.label }
				?? Self.optionalValueRead(ofLabel: callerRead.label, among: reads, sources: sources, in: world)
			guard let readIndex, readIndex < sources.count else { return nil }
			return declaration(of: callerRead.label, answering: sources[readIndex], callee: variant)
		}
	}

	/// Among `reads`, a fill's, the one of `label` only if available that its caller reads for the fill. A production world
	/// reads the label once per form (`Read.form`), and the call's nearest declaration of it answers each form it provides and
	/// no other, so every read answered is answered by that one declaration: the first names it, else the first read, which
	/// none answers.
	private static func optionalValueRead(ofLabel label: String, among reads: [ReadID], sources: [AnswerSource], in world: TypeFactsGraph) -> Int? {
		let indices = reads.indices.filter { world.read(reads[$0]).channel == .optionalValue && world.text(ofLabel: world.read(reads[$0]).label) == label }
		return indices.first { $0 < sources.count && sources[$0].kind != .none } ?? indices.first
	}

	/// Whether each of `facts`' caller reads, in their order, where `call` is reached as `variant`, is answered by no
	/// declaration from the call up to the root: the read reaches the root as what its caller would hand it, or no scope that
	/// encloses the call declares its label, and nothing the mock's body is declared inside declares a form it takes
	/// (`MockRootNames.outerDeclarations`), as an override of what the mock receives only if available, which it binds in its
	/// body, is not.
	func readsAnsweredAboveRoot(facts: FillFacts, call: DeclarationID, variant: VariantID) -> [Bool] {
		let edges = world.edges(from: call)
		let reads = Array(world.reads(of: facts.declaration))
		guard let edge = edges.firstIndex(of: facts.declaration) else { return facts.callerReads.map { _ in false } }
		let sources = Array(world.sources(ofCall: edge - edges.startIndex, of: variant))
		return zip(facts.callerReads, facts.parametersTakenOfCallerReads).map { callerRead, parameter in
			let readIndex = reads.indices.first { world.read(reads[$0]).channel == .value && world.text(ofLabel: world.read(reads[$0]).label) == callerRead.label }
				?? Self.optionalValueRead(ofLabel: callerRead.label, among: reads, sources: sources, in: world)
			guard let readIndex, readIndex < sources.count else { return false }
			return isAnsweredAboveRoot(reading: parameter, source: sources[readIndex], callee: variant)
		}
	}

	/// The declaration visible where `call`, reached as `variant`, declares the fill `facts` are of, of each label the fill's
	/// tree reads from above it, in label order: one of the call's own children, else a value the call is forwarded, which its
	/// function takes, else the caller's nearest declaration. Then, in a mock root's world, each builder `mock()` takes that
	/// a node of the fill's tree binds a place from (`NodeRecords.mockPlaceBuilderBindings(of:in:)`), once, in the order the
	/// tree first binds it, which the fill captures as the walk's does.
	/// A label whose nearest declaration is a mock root's, which binds it apart from its label, is declared by the binding of
	/// the forms the fill's tree reads (`mockRootBindingApart(of:above:reading:)`).
	func visibleDeclarations(facts: FillFacts, call: DeclarationID, variant: VariantID) -> [Property] {
		let read = facts.readLabels.filter { !facts.labelsHiddenByFieldsOfOtherForms.contains($0) }.compactMap { label in
			callsOwnDeclaration(of: label, call: call)
				?? mockRootBindingApart(of: label, above: variant, reading: formsRead(ofLabel: label, by: facts, call: call))
				?? (labelsAnsweredApart(byCallsOf: variant).contains(label) ? optionalDeclaration(ofLabelAnsweredApart: label, above: variant) : nearestDeclaration(of: label, above: variant))
		}
		return read + placeBuilders(boundInTreeOf: facts.declaration, besideLabels: Set(read.map(\.label)))
	}

	/// The labels that some calls of `variant`, a call that fills a place, answer with a declaration and others with `nil`,
	/// where nothing on some route to it declares the label: the calls share the fills' functions, which read such a label as
	/// the optional each of the functions around them holds.
	func labelsAnsweredApart(byCallsOf variant: VariantID) -> Set<String> {
		labelsAnsweredApart[variant] ?? []
	}

	/// The variants of `world`'s calls that fill a place, by each label only if available that some calls of the variant
	/// answer with a declaration and others with `nil`: found in one pass over the variants. A mock world's root binds a
	/// value for each label its calls read, so none of its calls answers `nil`.
	private static func variantsAnsweredApartByLabel(in world: TypeFactsGraph) -> [String: [VariantID]] {
		guard !world.isMockWorld else { return [:] }
		var variantsByLabel = [String: [VariantID]]()
		for variant in 0..<Int32(world.variantCount) where world.construction(of: world.declaration(of: variant)) == .seamCall && world.edges(from: world.declaration(of: variant)).contains(where: { world.construction(of: $0) == .fill }) {
			GenerationWork.record(world.edges(from: world.declaration(of: variant)).count + world.reads(of: world.declaration(of: variant)).count, by: .findingLabelsAnsweredApart)
			for (position, read) in world.reads(of: world.declaration(of: variant)).enumerated() where world.read(read).channel == .optionalValue {
				let answers = world.callAnswers(of: variant, at: position)
				guard answers.contains(.nilValue), answers.contains(.declaration) else { continue }
				variantsByLabel[world.text(ofLabel: world.read(read).label), default: []].append(variant)
			}
		}
		return variantsByLabel
	}

	/// The declaration of `label`, one the calls of `variant` answer apart, that its fills' functions read: the nearest one
	/// above the call, else the nearest on any other route to it, as an optional, since a call around which nothing declares
	/// the label binds it to `nil` (`FilledCallRecords.Fill.labelsCallsAnswerApart`).
	private func optionalDeclaration(ofLabelAnsweredApart label: String, above variant: VariantID) -> Property? {
		(nearestDeclaration(of: label, above: variant) ?? nearestDeclarationsOfLabelsAnsweredApart[variant]?[label])
			.map { $0.typeDescription.isOptional ? $0 : $0.asOptionalProperty }
	}

	/// The declaration of `label` nearest to each of `variants` on some route of the calls that lead to it, nearest first and
	/// in variant order, for those that some other route reaches with nothing declared under the label. The routes are walked
	/// up from `variants`, each call once and no farther than a declaration, so that a label costs only the calls between
	/// those that read it and what declares it.
	private func declarationsOnRoutes(of label: String, to variants: [VariantID], callersByVariant: [[VariantID]]) -> [(variant: VariantID, nearest: Property?)] {
		let number = ownDeclarations.number(ofLabel: label)
		var declaredByVariant = [VariantID: Property?]()
		var calleesByCaller = [VariantID: [VariantID]]()
		var pending = variants
		for variant in variants {
			declaredByVariant.updateValue(nil, forKey: variant)
		}
		while let callee = pending.popLast() {
			for caller in callersByVariant[Int(callee)] {
				GenerationWork.record(1, by: .walkingRoutesOfLabelsAnsweredApart)
				calleesByCaller[caller, default: []].append(callee)
				guard declaredByVariant[caller] == nil else { continue }
				let declared = declaration(ofLabel: label, numbered: number, by: caller)
				declaredByVariant.updateValue(declared, forKey: caller)
				if declared == nil {
					pending.append(caller)
				}
			}
		}
		for variant in variants {
			declaredByVariant.updateValue(declaration(ofLabel: label, numbered: number, by: variant), forKey: variant)
		}
		var nearestAbove = [VariantID: Property]()
		var declaring = declaredByVariant.keys.filter { declaredByVariant[$0] != .some(nil) }.sorted()
		var next = 0
		while next < declaring.count {
			let caller = declaring[next]
			next += 1
			let callees = calleesByCaller[caller, default: []].sorted()
			GenerationWork.record(callees.count, by: .findingNearestDeclarationsOnRoutes)
			for callee in callees where nearestAbove[callee] == nil {
				nearestAbove[callee] = declaredByVariant[caller].flatMap(\.self) ?? nearestAbove[caller]
				if declaredByVariant[callee] == .some(nil) {
					declaring.append(callee)
				}
			}
		}
		var isUndeclaredOnSomeRoute = Set<VariantID>()
		pending = rootDeclarations.contains { $0.label == label } ? [] : declaredByVariant.keys.filter { world.declaration(of: $0) == world.rootDeclaration && declaredByVariant[$0] == .some(nil) }
		while let caller = pending.popLast() {
			let callees = calleesByCaller[caller, default: []]
			GenerationWork.record(callees.count, by: .findingRoutesNothingDeclaresLabelOn)
			for callee in callees where isUndeclaredOnSomeRoute.insert(callee).inserted && declaredByVariant[callee] == .some(nil) {
				pending.append(callee)
			}
		}
		return variants.filter(isUndeclaredOnSomeRoute.contains).map { ($0, nearestAbove[$0]) }
	}

	/// What the scope of `variant` declares under `label`, whose number `ownDeclarations` gives.
	private func declaration(ofLabel label: String, numbered number: Int32?, by variant: VariantID) -> Property? {
		let binder = world.declaration(of: variant)
		return ownDeclarations.built(number, by: binder) ?? fillBinding(ofLabel: label, fill: variant) ?? ownDeclarations.received(number, by: binder, forwardedOnly: true)
	}

	/// The name a mock root binds each of `visibleDeclarations(facts:call:variant:)` under apart from its label, by label: the
	/// fill binds the label to that name before its tree, as the walk's fill bound it.
	func rootBindingNamesApart(facts: FillFacts, call: DeclarationID, variant: VariantID) -> [String: String] {
		var names = [String: String]()
		for label in facts.readLabels where !facts.labelsHiddenByFieldsOfOtherForms.contains(label) && callsOwnDeclaration(of: label, call: call) == nil {
			guard let binding = mockRootBindingApart(of: label, above: variant, reading: formsRead(ofLabel: label, by: facts, call: call)) else { continue }
			names[label] = world.rootLevelNames.bindingNameApart(of: binding)
		}
		return names
	}

	/// The forms of `label` the tree of the fill `facts` are of, a fill of `call`, receives.
	private func formsRead(ofLabel label: String, by facts: FillFacts, call: DeclarationID) -> Set<Property> {
		(world.scope(of: call).fillReceivedProperties[facts.hole.site] ?? []).filter { $0.label == label }
	}

	/// The binding a mock's root makes of `label` apart from it that provides every form of `formsRead`, where the nearest
	/// declaration of `label` above `variant` is the root's (`FillFacts.mockRootBindingsApart(ofLabel:in:)`), and `nil` where
	/// a scope beneath the root declares the label, the root binds it under its label, or no one binding provides those forms.
	private func mockRootBindingApart(of label: String, above variant: VariantID, reading formsRead: Set<Property>) -> Property? {
		guard world.isMockWorld else { return nil }
		let number = ownDeclarations.number(ofLabel: label)
		var variant = variant
		while let (caller, _) = callerByVariant[Int(variant)] {
			let binder = world.declaration(of: caller)
			guard ownDeclarations.built(number, by: binder) == nil, fillBinding(ofLabel: label, fill: caller) == nil, receivedDeclaration(number, by: binder) == nil else {
				guard binder == world.rootDeclaration else { return nil }
				let providing = FillFacts.mockRootBindingsApart(ofLabel: label, in: world).filter { formsRead.isSubset(of: CycleParameter.forms(providedBy: $0)) }
				return providing.count == 1 ? providing.first : nil
			}
			variant = caller
		}
		return nil
	}

	/// Whether the fill `facts` are of, a fill of `call`, reads a label from above it that none of the call's own children
	/// declares and the call is not forwarded, which the caller's nearest declaration answers in the form the caller
	/// declares it (`visibleDeclarations(facts:call:variant:)`): a value, or a wrapper whose instance the fill reads.
	func readsCallersDeclaration(facts: FillFacts, call: DeclarationID) -> Bool {
		facts.readLabels.contains { callsOwnDeclaration(of: $0, call: call) == nil }
	}

	/// The declaration of `label` that `call` holds itself where it declares its fills: one of its own children, else a value
	/// it is forwarded, which its function takes.
	private func callsOwnDeclaration(of label: String, call: DeclarationID) -> Property? {
		let number = ownDeclarations.number(ofLabel: label)
		return ownDeclarations.built(number, by: call) ?? ownDeclarations.received(number, by: call, forwardedOnly: true)
	}

	/// The builders `mock()` takes that `fill` or a node of its tree binds a place from, once each, in the order a walk of
	/// the tree from `fill` meets them, leaving out a label among `labels`.
	private func placeBuilders(boundInTreeOf fill: DeclarationID, besideLabels labels: Set<String>) -> [Property] {
		guard world.isMockWorld else { return [] }
		var builders = [Property]()
		var labelsTaken = labels
		var visited: Set = [fill]
		var pending = [fill]
		while let declaration = pending.popLast() {
			for binding in NodeRecords.mockPlaceBuilderBindings(of: declaration, in: world) where labelsTaken.insert(binding.builder.label).inserted {
				builders.append(binding.builder)
			}
			for target in world.edges(from: declaration).reversed() where visited.insert(target).inserted {
				pending.append(target)
			}
		}
		return builders
	}

	/// Whether the nearest declaration of `property`'s label, where `call`, reached as `variant`, declares its fills, binds
	/// `property` and is not being built, as `FillFacts.callerDeclarations(of:handing:in:)` answers it in the tree: one of the call's own
	/// children, else the nearest declaration of the scopes that enclose it (a property one of them builds, else one its type
	/// receives or forwards), where the declaration on the route to the call is being built. What the call's type receives
	/// is what its caller hands it, not a declaration where it declares its fills.
	func binds(_ property: Property, whereCallDeclaresFills call: DeclarationID, variant: VariantID) -> Bool {
		// Each scope from the call up to the root, the variant it is reached as, and the declaration of it on the route to the
		// call, which is being built.
		let scopes = sequence(first: (binder: call, variant: variant, builtDeclaration: DeclarationID?.none)) { binder, variant, _ in
			callerByVariant[Int(variant)].map { caller, _ in (binder: world.declaration(of: caller), variant: caller, builtDeclaration: binder) }
		}
		return scopes.lazy.compactMap { binder, _, builtDeclaration -> Bool? in
			if let (declaration, declared) = world.edges(from: binder).lazy.filter({ world.construction(of: $0) != .fill }).compactMap({ declaration in world.property(of: declaration).map { (declaration, $0) } }).first(where: { $0.1.label == property.label }) {
				declaration != builtDeclaration && CycleParameter.forms(providedBy: declared).contains(property)
			} else if binder != call, let declared = world.scope(of: binder).instantiable.dependencies.lazy.map(\.property).first(where: { $0.label == property.label }) {
				CycleParameter.forms(providedBy: declared).contains(property)
			} else {
				nil
			}
		}.first ?? false
	}

	/// The variant that first calls `variant`, in variant order: the one the world's routes lead up through, on a cycle too,
	/// which every reader of a variant's caller asks here, so a world maps its variants to their callers once.
	/// `nil` for the root and a variant nothing calls.
	func caller(of variant: VariantID) -> VariantID? {
		callerByVariant[Int(variant)]?.caller
	}

	// MARK: Private

	private let world: TypeFactsGraph
	/// The variant that calls each variant, and the index of the edge it calls it on; `nil` for the root's.
	private let callerByVariant: [(caller: VariantID, edge: Int)?]
	/// `labelsAnsweredApart(byCallsOf:)`, for the variants that have any.
	private var labelsAnsweredApart = [VariantID: Set<String>]()
	/// By variant and label, the declaration nearest above the variant of each of `labelsAnsweredApart`.
	private var nearestDeclarationsOfLabelsAnsweredApart = [VariantID: [String: Property]]()
	/// Each declaration's variants, in variant order, found in the same pass over the variants as their callers: a filled
	/// call that passes a place up is refused when it is reached on more than one route.
	let variantsByDeclaration: [DeclarationID: [VariantID]]
	/// What a mock's body is declared inside (`MockRootNames.outerDeclarations`), or a seam's root is handed
	/// (`SeamTree.rootDeclarations`), empty for any other root: the nearest declaration of a label no scope of the world
	/// declares.
	private let rootDeclarations: [Property]
	/// Whether the tree beneath each declaration of `world` holds a place, by declaration (`holdsPlace(beneath:)`).
	private let holdsPlaceByDeclaration: [Bool]
	/// Each declaration's own declarations of a label, by the label's number (`OwnDeclarations`).
	private let ownDeclarations: OwnDeclarations
	/// The facts of the fills of each call one of whose fills holds a call of a seam or a public mock, in the order of the
	/// call's fill arguments, `nil` where node records refuse them, made ahead where the sources were asked to: what a climb
	/// from such a call through the fills above it reads (`fillFacts(of:)`). The facts of any other call are made where a
	/// climb reads them.
	private let factsMadeAhead: [DeclarationID: [FillFacts]?]

	/// What each declaration of a world declares itself, by label: the properties of its children that are not fills, in
	/// edge order, then those its type receives or forwards, in their order. Made once for the world, so a question of a
	/// label compares numbers rather than copying each child's property out of the world: the records of a world's filled
	/// calls are made by several tasks at once, and each copy of a shared property retains and releases the same objects
	/// from every task, which cost those tasks most of their time.
	private struct OwnDeclarations {
		init(world: TypeFactsGraph) {
			var numberByLabel = [String: Int32]()
			func number(of label: String) -> Int32 {
				if let number = numberByLabel[label] {
					return number
				} else {
					let number = Int32(numberByLabel.count)
					numberByLabel[label] = number
					return number
				}
			}
			var builtStarts = [Int32]()
			var builtLabels = [Int32]()
			var builtProperties = [Property]()
			var receivedStarts = [Int32]()
			var receivedLabels = [Int32]()
			var receivedProperties = [Property]()
			var receivedIsForwarded = [Bool]()
			builtStarts.reserveCapacity(world.declarationCount + 1)
			receivedStarts.reserveCapacity(world.declarationCount + 1)
			for declaration in 0..<DeclarationID(world.declarationCount) {
				builtStarts.append(Int32(builtLabels.count))
				for edge in world.edges(from: declaration) where world.construction(of: edge) != .fill {
					if let property = world.property(of: edge) {
						builtLabels.append(number(of: property.label))
						builtProperties.append(property)
					}
				}
				receivedStarts.append(Int32(receivedLabels.count))
				for dependency in world.scope(of: declaration).instantiable.dependencies {
					receivedLabels.append(number(of: dependency.property.label))
					receivedProperties.append(dependency.property)
					receivedIsForwarded.append(dependency.source == .forwarded)
				}
			}
			builtStarts.append(Int32(builtLabels.count))
			receivedStarts.append(Int32(receivedLabels.count))
			GenerationWork.record(world.declarationCount + builtLabels.count + receivedLabels.count, by: .indexingOwnDeclarationsByLabel)
			self.numberByLabel = numberByLabel
			self.builtStarts = builtStarts
			self.builtLabels = builtLabels
			self.builtProperties = builtProperties
			self.receivedStarts = receivedStarts
			self.receivedLabels = receivedLabels
			self.receivedProperties = receivedProperties
			self.receivedIsForwarded = receivedIsForwarded
		}

		/// The number of `label`, or `nil` where no declaration of the world declares it.
		func number(ofLabel label: String) -> Int32? {
			numberByLabel[label]
		}

		/// The first child of `declaration` that is not a fill and is built as `label`, or `nil` where none is.
		func built(_ label: Int32?, by declaration: DeclarationID) -> Property? {
			builtIndex(of: label, by: declaration).map { builtProperties[$0] }
		}

		/// Whether a child of `declaration` that is not a fill is built as `label`.
		func builds(_ label: Int32?, by declaration: DeclarationID) -> Bool {
			builtIndex(of: label, by: declaration) != nil
		}

		/// The first property of `label` that `declaration`'s type receives or forwards (only forwards, where
		/// `forwardedOnly`), or `nil` where none is.
		func received(_ label: Int32?, by declaration: DeclarationID, forwardedOnly: Bool) -> Property? {
			receivedIndex(of: label, by: declaration, forwardedOnly: forwardedOnly).map { receivedProperties[$0] }
		}

		/// Whether `declaration`'s type receives or forwards (only forwards, where `forwardedOnly`) a property of `label`.
		func receives(_ label: Int32?, by declaration: DeclarationID, forwardedOnly: Bool) -> Bool {
			receivedIndex(of: label, by: declaration, forwardedOnly: forwardedOnly) != nil
		}

		private let numberByLabel: [String: Int32]
		/// Where each declaration's built children start in `builtLabels` and `builtProperties`, then one past the last.
		private let builtStarts: [Int32]
		private let builtLabels: [Int32]
		private let builtProperties: [Property]
		/// Where each declaration's received and forwarded properties start in the received columns, then one past the last.
		private let receivedStarts: [Int32]
		private let receivedLabels: [Int32]
		private let receivedProperties: [Property]
		private let receivedIsForwarded: [Bool]

		private func builtIndex(of label: Int32?, by declaration: DeclarationID) -> Int? {
			guard let label else { return nil }
			return (Int(builtStarts[Int(declaration)])..<Int(builtStarts[Int(declaration) + 1])).first { builtLabels[$0] == label }
		}

		private func receivedIndex(of label: Int32?, by declaration: DeclarationID, forwardedOnly: Bool) -> Int? {
			guard let label else { return nil }
			return (Int(receivedStarts[Int(declaration)])..<Int(receivedStarts[Int(declaration) + 1])).first { receivedLabels[$0] == label && (!forwardedOnly || receivedIsForwarded[$0]) }
		}
	}

	/// The declaration that answers a read `source` hands `callee`, built before the read, or `nil` where none does.
	/// A read nothing above answers (`.none`) is answered by none: no fill these records make reads a caller's value that
	/// no declaration above the call binds (no test of a filled call reaches one), and the records of filled calls are
	/// made only where a test turns them on (`NodeRecordsObservation.recordsFilledCalls`).
	private func declaration(of label: String, answering source: AnswerSource, callee: VariantID) -> Property? {
		// The call's own edge to the fill answers a read of a field the fill binds with that field (the fill channel): a caller
		// read is a field no place of the case carries, so the call's own declaration of the label answers it, as
		// `argument(reading:call:variant:)` reads it, else the caller's nearest declaration. A value the call forwards to the
		// seam is one: where a plain route carries it to the fill in its values and a `@Sendable` route, which carries none,
		// reaches the same fill, the root level function of the `@Sendable` route hands it what the call forwards.
		guard source.kind != .bound || source.payload != world.declaration(of: callee) else {
			return callsOwnDeclaration(of: label, call: world.declaration(of: callee)) ?? nearestDeclaration(of: label, above: callee)
		}
		var source = source
		var callee = callee
		// The callee's caller answers its read at the position the source names; the root's caller is what the mock's body
		// is declared inside.
		while source.kind == .passedThrough {
			guard let (caller, edge) = callerByVariant[Int(callee)] else { return rootDeclarations.first { $0.label == label } }
			if let bound = fillBinding(ofLabel: label, fill: caller) {
				return bound
			}
			source = world.sources(ofCall: edge, of: caller)[world.sources(ofCall: edge, of: caller).startIndex + Int(source.payload)]
			callee = caller
		}
		guard source.kind == .bound else { return nil }
		// A member of a loop of builders makes its loop's wrappers again at the top of its function, its own label's
		// included, which answers a read of the label beneath it before anything its parent binds (the world's
		// `madeAgainAnswer`): the fill reads that rebinding, which a function hoisted beneath the member takes as its
		// parameter of the label, as 2.4.5's fill reads it.
		guard !world.answerIsMadeAgain[Int(source.answer)] else {
			return world.propertyTable[Int(world.answerProperties[Int(source.answer)])]
		}
		// The declaration that binds the read: a property its scope builds, else one its type receives or forwards.
		let binder = source.payload
		let number = ownDeclarations.number(ofLabel: label)
		return ownDeclarations.built(number, by: binder) ?? ownDeclarations.received(number, by: binder, forwardedOnly: false)
	}

	/// Whether the read `source` hands `callee` of `parameter`'s label is answered by no declaration from `callee` up to the
	/// root nor by what the mock's body is declared inside, or by a declaration the scope that answers it builds after the
	/// child that holds the call, as `declaration(of:answering:callee:)` follows it.
	private func isAnsweredAboveRoot(reading parameter: Property, source: AnswerSource, callee: VariantID) -> Bool {
		let label = parameter.label
		guard source.kind != .bound || source.payload != world.declaration(of: callee) else {
			// The call's own declaration of the label, such as a value it forwards to the seam, answers the read where the call
			// declares its fills (`declaration(of:answering:callee:)`); else the nearest declaration of the scopes that enclose
			// the call.
			guard callsOwnDeclaration(of: label, call: world.declaration(of: callee)) == nil else { return false }
			let number = ownDeclarations.number(ofLabel: label)
			var variant = callee
			while let (caller, _) = callerByVariant[Int(variant)] {
				let binder = world.declaration(of: caller)
				if ownDeclarations.builds(number, by: binder) {
					return buildsDeclaration(of: label, after: world.declaration(of: variant), in: binder)
				}
				guard !ownDeclarations.receives(number, by: binder, forwardedOnly: false) else { return false }
				variant = caller
			}
			return !isDeclaredAroundMockBody(providing: parameter)
		}
		var source = source
		var callee = callee
		var route: DeclarationID?
		while source.kind == .passedThrough {
			guard let (caller, edge) = callerByVariant[Int(callee)] else { return !isDeclaredAroundMockBody(providing: parameter) }
			source = world.sources(ofCall: edge, of: caller)[world.sources(ofCall: edge, of: caller).startIndex + Int(source.payload)]
			route = world.declaration(of: callee)
			callee = caller
		}
		let binder = world.declaration(of: callee)
		guard let route, source.kind == .none || source.payload == binder else { return false }
		return buildsDeclaration(of: label, after: route, in: binder)
	}

	/// Whether `binder` builds its declaration of `label` after its child `route`, in the facts' build order
	/// (`TypeFactsEdge.buildPosition`): a value the mock's root promotes only for what a fill reads, which the walk builds
	/// before the call, as its siblings' order puts what a call's fills read first, and the facts after it.
	private func buildsDeclaration(of label: String, after route: DeclarationID, in binder: DeclarationID) -> Bool {
		let edges = Array(world.edges(from: binder))
		let edgeFacts = Array(world.edgeFacts(from: Int(binder)))
		guard let routeIndex = edges.firstIndex(of: route),
		      let declarationIndex = edges.indices.first(where: { world.construction(of: edges[$0]) != .fill && world.property(of: edges[$0])?.label == label })
		else { return false }
		return edgeFacts[declarationIndex].buildPosition > edgeFacts[routeIndex].buildPosition
	}

	/// The parameter the function of `fill`, a fill's node, takes of `label` it reads of its caller, or `nil` where `fill` is
	/// none, its call's facts are refused, or it takes no parameter of the label.
	private func fillParameter(ofLabel label: String, fill variant: VariantID) -> Property? {
		fillFacts(of: variant)?.parametersTakenOfCallerReads.first { $0.label == label }
	}

	/// The declaration of `label` that the fill whose node is reached as `variant` binds before its tree from what it is
	/// handed, a field of its case or a value it takes, as its function declares it (`Field.takenDeclaration`: a deferred
	/// parameter's memo, where the fill binds the memo), or `nil` where `variant` is no fill's node or the fill binds no
	/// field of the label. A seam call inside a fill nested in it reads that binding, which the nested fill's function
	/// captures, as the tree's call does.
	private func fillBinding(ofLabel label: String, fill variant: VariantID) -> Property? {
		guard let facts = fillFacts(of: variant), facts.bound.contains(label) || facts.parametersTaken.contains(where: { $0.property.label == label }) else { return nil }
		return (facts.parametersTaken + facts.payloadFields).first { $0.property.label == label }?.takenDeclaration
	}

	/// The declaration of the field of `label` the fill enclosing `variant` binds, where the nearest declaration of `label`
	/// above `variant` is that field, or `nil` where it is not: a memo its tree reads inside a `@Sendable` function, which the
	/// fill binds as the value, as the tree does (`ScopeGenerator.fillDeferredLabelsReadInsideSendableFunction`), and a
	/// rename beneath reads, never an instance; or the memo of a deferred field, whose instance a rename beneath reads.
	func fillBinding(ofLabel label: String, above variant: VariantID) -> Property? {
		let number = ownDeclarations.number(ofLabel: label)
		var variant = variant
		while let (caller, _) = callerByVariant[Int(variant)] {
			let binder = world.declaration(of: caller)
			guard ownDeclarations.built(number, by: binder) == nil else { return nil }
			if let bound = fillBinding(ofLabel: label, fill: caller) {
				return bound
			}
			guard receivedDeclaration(number, by: binder) == nil else { return nil }
			variant = caller
		}
		return nil
	}

	/// What `binder` receives or forwards of the label numbered `number`, as a climb from beneath it meets it: of a call of
	/// another module's public mock, only what it is forwarded, which its function takes. What such a call receives is a
	/// parameter of the called mock, handed from the caller's scope, which declares nothing where the call declares its
	/// fills: a fill of the call, and one nested in such a fill, reads the caller's nearest declaration, as the tree's does
	/// (`Scope`'s `callersOwnLabels`), and a read of it through the parameter's form would miss a caller's
	/// `LazilyInstantiated`.
	private func receivedDeclaration(_ number: Int32?, by binder: DeclarationID) -> Property? {
		ownDeclarations.received(number, by: binder, forwardedOnly: world.scope(of: binder).publicMockCall != nil)
	}

	/// The facts of the fill whose node is reached as `variant`, or `nil` where `variant` is no fill's node or its call's facts
	/// are refused.
	private func fillFacts(of variant: VariantID) -> FillFacts? {
		let fill = world.declaration(of: variant)
		guard world.construction(of: fill) == .fill,
		      let (callVariant, edge) = callerByVariant[Int(variant)]
		else { return nil }
		let call = world.declaration(of: callVariant)
		guard let allFacts = factsMadeAhead[call] ?? Self.factsOfFills(of: call, in: world) else { return nil }
		// A fill node that several cases of the call fill is reached as a variant per case: the case is the one whose fill
		// argument the edge to the variant carries, and its function's parameter is what the fill's tree reads.
		let caseKey = Self.caseKey(ofFillEdge: world.edges(from: call).startIndex + edge, of: call, in: world)
		return allFacts.first { $0.declaration == fill && ScopeGenerator.fillCaseKey(of: $0.hole) == caseKey }
	}

	/// The facts of the fills of `call`, in the order of its fill arguments, or `nil` where node records refuse them.
	private static func factsOfFills(of call: DeclarationID, in world: TypeFactsGraph) -> [FillFacts]? {
		guard case let .facts(facts) = FillFacts.of(call: call, in: world) else { return nil }
		return facts
	}

	/// The key of the case whose fill argument `call`'s edge at `edge`, an index of the world's edges, carries, or `nil` where
	/// the edge carries none.
	static func caseKey(ofFillEdge edge: Int, of call: DeclarationID, in world: TypeFactsGraph) -> String? {
		let scope = world.scope(of: call)
		// The world makes a fill of each `.fill` among the call's `holeArguments`, recording its index there as `holeIndex`.
		return world.fillIndices(ofEdgesIn: edge..<(edge + 1)).first.map { ScopeGenerator.fillCaseKey(of: scope.hole(ofArgumentAt: Int(world.fill($0).holeIndex))) }
	}

	/// Whether what the mock's body is declared inside declares `parameter`'s label in a form that provides it: the form
	/// itself, or, for a `LazilyInstantiated` or `SendableLazilyInstantiated` parameter, its instance in the parameter's
	/// optionality, which the call wraps as `argument(reading:declaredAs:)` does.
	private func isDeclaredAroundMockBody(providing parameter: Property) -> Bool {
		rootDeclarations.first { $0.label == parameter.label }.map { declared in
			let forms = CycleParameter.forms(providedBy: declared)
			let wrappedInstance = parameter.asLazilyInstantiatedInstanceProperty.map { parameter.typeDescription.isOptional ? $0.asOptionalProperty : $0 }
			return forms.contains(parameter) || wrappedInstance.map(forms.contains) ?? false
		} ?? false
	}

	/// The nearest declaration of `label` in the scopes that enclose `variant`'s declaration: a property one of them builds, else
	/// one its type receives or forwards, else what a mock's body is declared inside. A type that receives the label by value
	/// where a `LazilyInstantiated` or a `SendableLazilyInstantiated` above it answers the read binds nothing of its own: its
	/// body reads the wrapper's instance, and the label names the wrapper there, or the wrapper's declaration above where it
	/// receives the label only if available (`NodeRecords.readsLazilyInstantiatedInstanceOnlyIfAvailable`)
	/// (`NodeRecords.lazilyInstantiatedWrapper(answeringReceiveOf:of:variant:in:)`). A fill's node is one variant for every
	/// route to it, keyed by the route met first, while its function takes the wrapper where any route hands it one: what
	/// the fill takes of the label is its function's parameter (`fillParameter(ofLabel:fill:)`).
	private func nearestDeclaration(of label: String, above variant: VariantID) -> Property? {
		let number = ownDeclarations.number(ofLabel: label)
		var variant = variant
		// The types on a cycle the walk passes before it meets a declaration, nearest first: each is built by a function a
		// lazy cycle closes on, which may take the label as a parameter.
		var cycleMembersPassed = [DeclarationID]()
		while let (caller, _) = callerByVariant[Int(variant)] {
			let binder = world.declaration(of: caller)
			if let declared = ownDeclarations.built(number, by: binder) {
				return declaration(declared, seenThrough: cycleMembersPassed)
			} else if let bound = fillBinding(ofLabel: label, fill: caller) {
				return declaration(bound, seenThrough: cycleMembersPassed)
			} else if let declared = receivedDeclaration(number, by: binder), !NodeRecords.readsLazilyInstantiatedInstanceOnlyIfAvailable(label, of: binder, variant: caller, in: world) {
				return declaration(
					fillParameter(ofLabel: label, fill: caller)
						?? NodeRecords.lazilyInstantiatedWrapper(answeringReceiveOf: label, of: binder, variant: caller, in: world)
						?? declared,
					seenThrough: cycleMembersPassed,
				)
			} else {
				if world.isOnCycle(binder) {
					cycleMembersPassed.append(binder)
				}
				variant = caller
			}
		}
		return rootDeclarations.first { $0.label == label }.map { declaration($0, seenThrough: cycleMembersPassed) }
	}

	/// What the scopes beneath `cycleMembersPassed`, nearest first, see of `declared`, a declaration above them all: the
	/// declaration itself, unless it is a `LazilyInstantiated` and the function of one of them, which a lazy cycle closes on,
	/// takes its label as a parameter (`CycleParameter`), a label a declaration between the function and a call that closes
	/// on it declares. Such a function whose body receives the label only by value takes the value, and its parameter is
	/// the nearest declaration beneath it: a read there of the instance of the wrapper above would read `.instance` of a
	/// value. A body that receives the wrapper takes the wrapper, whose instance the read takes as it would above.
	private func declaration(_ declared: Property, seenThrough cycleMembersPassed: [DeclarationID]) -> Property {
		guard declared.propertyType.isLazilyInstantiated, !cycleMembersPassed.isEmpty, let instance = declared.asLazilyInstantiatedInstancePropertyOfDeclaredBinding else { return declared }
		for member in cycleMembersPassed where world.labelsDeclaredBetweenFunctionAndItsClosers(of: member).contains(declared.label) {
			return FilledCallRecords.receivedForms(ofLabel: declared.label, beneath: member, in: world).contains { $0.property.propertyType.isLazilyInstantiated } ? declared : instance
		}
		return declared
	}

	/// What `call`, reached as `variant`, hands `parameter` read of its own scope: its own declaration of the label, else the
	/// nearest declaration above it.
	func argument(reading parameter: Property, call: DeclarationID, variant: VariantID) -> ArgumentSource {
		(callsOwnDeclaration(of: parameter.label, call: call) ?? nearestDeclaration(of: parameter.label, above: variant)).map { Self.argument(reading: parameter, declaredAs: $0) } ?? .nil
	}

	/// What a call hands `parameter` where `declared` is the nearest declaration of its label, as
	/// `ScopeGeneratorUnderConstruction` hands a fill's caller read.
	private static func argument(reading parameter: Property, declaredAs declared: Property) -> ArgumentSource {
		let forms = CycleParameter.forms(providedBy: declared)
		guard parameter.formsReadByOnlyIfAvailableReceive.contains(where: forms.contains) else {
			guard let instanceProperty = parameter.asLazilyInstantiatedInstanceProperty, instanceProperty.formsReadByOnlyIfAvailableReceive.contains(where: forms.contains) else { return .nil }
			let instance = argument(reading: instanceProperty, declaredAs: declared)
			let wrapperType = parameter.typeDescription.unwrapped
			return declared.typeDescription.isOptional
				? .optionalWrapper(of: instance, wrapperType: wrapperType)
				: .wrapper(of: instance, wrapperType: wrapperType)
		}
		return !parameter.propertyType.isLazilyInstantiated && declared.propertyType.isLazilyInstantiated
			? .lazyInstance(label: parameter.label, throughOptional: false)
			: .binding(label: parameter.label)
	}
}

extension NodeRecords {
	/// The claim of `declaration` as `seamCall` where it calls another module's seam and fills a place of it, in a production
	/// world, above `seamCallClaim(of:in:)`, which claims a call that passes every builder up. It discharges what that claim
	/// does, a receive only if available among them, which the call is passed `nil` for where `OnlyIfAvailableAnswers` finds
	/// it unavailable (`filledSeamCallRecord`), but `fill`, and refuses the call with why its records do not assemble, or
	/// `fill` where a test turns off records of filled calls. A production world holds no call of a public mock, which only
	/// a mock root's world builds (`DependencyTreeGenerator.publicMockLeafInstantiable(of:calling:takesBuildersFromOwnEnums:)`),
	/// so no fill the call passes is one.
	static func filledSeamCallClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordWholeWorldFacts, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordClaim? {
		// A mock root's world builds every seam inline, so it holds no seam call to fill (`seamCallClaim(of:in:)`), and its nodes
		// are the mock writer's alone (`claim(of:in:)`): the same check guards both seam call claims.
		guard !world.isMockWorld, callsSeam(declaration, in: world), fillsAPlace(declaration, in: world) else { return nil }
		// A call held in a wrapper, erased or not, or in a `@Sendable` function is bound as a built place of its form is, which
		// discharges what each claim of its form does: the three claim apart kinds of wrapper today, and their union stays
		// right where a form is claimed by more than one.
		let wrapperDischarges = [erasedClaim(of: declaration, in: world), lazyClaim(of: declaration, in: world), sendableClaim(of: declaration, in: world)].reduce(into: Set<NodeRecordRefusal>()) { discharges, claim in
			discharges.formUnion(claim?.discharges ?? [])
		}
		return NodeRecordClaim(
			kind: .seamCall,
			discharges: Set<NodeRecordRefusal>([.construction, .fill, .onlyIfAvailable]).union(wrapperDischarges),
			refusals: fillRefusals(ofCall: declaration, in: world, filledCalls: &filledCalls),
		)
	}

	/// Why node records leave `declaration`, a filled seam call, to the tree: `fill` where a test turns off records of
	/// filled calls (`NodeRecordsObservation.recordsFilledCalls`), else why the call's records do not assemble.
	private static func fillRefusals(ofCall declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordWholeWorldFacts, filledCalls: inout FilledCallRecordsMemo) -> [NodeRecordRefusal] {
		if NodeRecordsObservation.recordsFilledCalls {
			// Each route the call is reached on is spelled from its own records, but one beneath a fill a call around it
			// passes by name, which is never spelled.
			filledCalls.variants(of: declaration, in: world).filter { !filledCalls.isReachedOnlyThroughReenteredFill($0, in: world) }.flatMap { variant -> [NodeRecordRefusal] in
				// A walk that only finds which calls it reaches makes no records: they are made after it, in parallel
				// (`FilledCallRecordsMemo.madeInParallel(in:seamTree:declaredTypeNames:)`).
				filledCalls.defersRecords ? filledCalls.deferRecords(of: declaration, variant: variant) : refusals(of: filledCalls.records(of: declaration, variant: variant, in: world))
			}
		} else {
			[.fill]
		}
	}

	/// Why the records of a filled call's route keep the call's tree: why they were not made.
	static func refusals(of records: Result<FilledCallRecords, NodeRecordRefusal>) -> [NodeRecordRefusal] {
		switch records {
		case .success:
			[]
		case let .failure(refusal):
			[refusal]
		}
	}

	/// Whether `declaration`'s call fills a place of the seam it calls.
	static func fillsAPlace(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		world.scope(of: declaration).holeArguments.contains { holeArgument in
			switch holeArgument {
			case .fill:
				true
			case .passUp:
				false
			}
		}
	}
}
